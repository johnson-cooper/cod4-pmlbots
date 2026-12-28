/*
	pmlbots - Promod Competitive Bots: Search & Destroy team brain.

	Replaces Bot Warfare's stock bot_sd_attackers/bot_sd_defenders (which assume a 2:30 round and
	plant at random). Everything here uses only information a human player could have:
	  - own position, teammates, the bomb state, the round clock (visible HUD), and
	  - "hearing": a bombsite being used (plant/defuse) is only reacted to within earshot.
	It does NOT read enemy positions. Combat/aim stays in Bot Warfare's perception code.

	Design notes / tunables are documented in docs/BOT_DESIGN.md. All timing numbers below are
	starting values, not measured facts about real players (see docs/research/*.md).
*/

#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\bots\_bot_utility;

/*
	Entry point (replaces bot_sd_defenders/bot_sd_attackers). Started on every bot spawn.
*/
pml_sd_think()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );

	if ( level.gametype != "sd" )
	{
		return;
	}

	if ( !isdefined( level.bombzones ) || !level.bombzones.size )
	{
		return;
	}

	plan = pml_plan();

	self.pml_nadeready = gettime() + 4000;
	self.pml_key = undefined;
	self.pml_pos = undefined;
	self.pml_hold = false;
	self.pml_site = undefined;
	self.pml_flashed = false;
	self.pml_retakeflash = false;

	self.pml_faked = false;
	self.pml_commit_t = undefined;
	self.pml_anchor = undefined;
	self.pml_role = self pml_assign_role();

	self thread pml_release_on_death();

	if ( self.team == game[ "attackers" ] )
	{
		self BotBuiltinPrintConsole( "pml: " + self.name + " role " + self.pml_role + " style " + plan.style );
	}

	// per-bot, per-role start stagger: five bots never leave on the same frame (E1 first, anchor last)
	stagger = 0.2 + randomfloat( 0.8 );

	if ( self.pml_role == "E2" )
	{
		stagger += 1.0;
	}
	else if ( self.pml_role == "R1" )
	{
		stagger += 1.8;
	}
	else if ( self.pml_role == "R2" )
	{
		stagger += 2.6;
	}

	wait stagger;

	if ( self.team == game[ "attackers" ] )
	{
		self pml_attack( plan );
	}
	else
	{
		self pml_defend( plan );
	}
}

/*
	Roles from the playbook: specops = E1/E2 (entries), assault = R1/R2 (support / anchor+bomb),
	sniper = S. Ordered by entity number so the assignment is stable for the round.
*/
pml_assign_role()
{
	cls = self.pers[ "class" ];

	if ( !isdefined( cls ) )
	{
		return "R1";
	}

	idx = 0;
	me = self getentitynumber();

	for ( i = 0; i < level.players.size; i++ )
	{
		p = level.players[ i ];

		if ( !isdefined( p ) || p == self || p.team != self.team || !isdefined( p.pers[ "class" ] ) || p.pers[ "class" ] != cls )
		{
			continue;
		}

		if ( p getentitynumber() < me )
		{
			idx++;
		}
	}

	if ( cls == "specops" )
	{
		return pml_by_idx( idx, "E1", "E2", "E2" );
	}

	if ( cls == "sniper" )
	{
		return "S";
	}

	return pml_by_idx( idx, "R1", "R2", "R2" );
}

pml_by_idx( i, a, b, c )
{
	if ( i <= 0 )
	{
		return a;
	}

	if ( i == 1 )
	{
		return b;
	}

	return c;
}

/* Alive teammate with the given role, or undefined. */
pml_teammate_role( role )
{
	for ( i = 0; i < level.players.size; i++ )
	{
		p = level.players[ i ];

		if ( isdefined( p ) && p != self && isalive( p ) && p.team == self.team && p.sessionstate == "playing" && isdefined( p.pml_role ) && p.pml_role == role )
		{
			return p;
		}
	}

	return undefined;
}

/*
	Trade buddy: who I should be able to trade for (R1 backs E1, E2 backs R1, anchor stays with R1).
*/
pml_buddy_origin()
{
	want = [];

	if ( self.pml_role == "R1" )
	{
		want[ 0 ] = "E1";
		want[ 1 ] = "E2";
	}
	else if ( self.pml_role == "E2" )
	{
		want[ 0 ] = "R1";
		want[ 1 ] = "E1";
	}
	else if ( self.pml_role == "R2" )
	{
		want[ 0 ] = "R1";
		want[ 1 ] = "E2";
	}

	for ( i = 0; i < want.size; i++ )
	{
		b = self pml_teammate_role( want[ i ] );

		if ( isdefined( b ) )
		{
			return b.origin;
		}
	}

	return undefined;
}

pml_alive_count( team )
{
	n = 0;

	for ( i = 0; i < level.players.size; i++ )
	{
		p = level.players[ i ];

		if ( isdefined( p ) && isalive( p ) && p.team == team && p.sessionstate == "playing" )
		{
			n++;
		}
	}

	return n;
}

/*
	Team intel: what a player on this team has actually SEEN (visibility-traced by Bot Warfare
	perception). Stored as time + position, shared the way a call-out would be. Not omniscient:
	it only exists after a teammate had line of sight, and it ages out.
*/
pml_note_sighting()
{
	t = self.bot.target;

	if ( !isdefined( t ) || !isdefined( t.entity ) || !isplayer( t.entity ) || t.no_trace_time != 0 || t.trace_time <= 0 )
	{
		return;
	}

	if ( !isdefined( level.pml_intel ) )
	{
		level.pml_intel = [];
	}

	e = spawnstruct();
	e.pos = t.last_seen_pos;
	e.time = gettime();

	level.pml_intel[ self.team ] = e;

	self pml_record_hotspot( t.last_seen_pos );
}

/*
	Learning from this match only (game[] resets with the map, nothing is written to disk): remember
	where my side first SAW an enemy early in the round. Later rounds use these spots for opening
	stop-nades, like a team that has learned where the enemy shows up. Coordinates come from what the
	bots actually observed in-engine, never from a hand-typed map table.
*/
pml_record_hotspot( pos )
{
	tp = pml_timepassed();

	if ( tp < 6 || tp > 40 )
	{
		return;
	}

	side = pml_side();

	if ( !isdefined( level.pml_recorded ) )
	{
		level.pml_recorded = [];
	}

	if ( !isdefined( level.pml_recorded[ side ] ) )
	{
		level.pml_recorded[ side ] = 0;
	}

	if ( level.pml_recorded[ side ] >= 2 )
	{
		return;
	}

	n = pml_hotn( side );

	for ( i = 0; i < n; i++ )
	{
		if ( distance( game[ "pml_hotpos_" + side ][ i ], pos ) < 300 )
		{
			return;
		}
	}

	if ( n >= 8 )
	{
		for ( i = 1; i < n; i++ )
		{
			game[ "pml_hotpos_" + side ][ i - 1 ] = game[ "pml_hotpos_" + side ][ i ];
			game[ "pml_hottp_" + side ][ i - 1 ] = game[ "pml_hottp_" + side ][ i ];
		}

		n = 7;
	}

	game[ "pml_hotpos_" + side ][ n ] = pos;
	game[ "pml_hottp_" + side ][ n ] = tp;
	game[ "pml_hotn_" + side ] = n + 1;
	level.pml_recorded[ side ]++;
}

pml_side()
{
	if ( self.team == game[ "attackers" ] )
	{
		return "atk";
	}

	return "def";
}

pml_hotn( side )
{
	if ( !isdefined( game[ "pml_hotn_" + side ] ) )
	{
		game[ "pml_hotn_" + side ] = 0;
		game[ "pml_hotpos_" + side ] = [];
		game[ "pml_hottp_" + side ] = [];
	}

	return game[ "pml_hotn_" + side ];
}

/*
	Opening stop-nade: when the clock reaches the time my side first saw an enemy at a learned spot in
	an earlier round, the bot that can legally reach it throws a frag there (once per spot per round).
*/
pml_stop_nades()
{
	side = self pml_side();
	n = pml_hotn( side );

	if ( n < 1 )
	{
		return;
	}

	tp = pml_timepassed();

	if ( !isdefined( level.pml_hotused ) )
	{
		level.pml_hotused = [];
	}

	for ( i = 0; i < n; i++ )
	{
		key = side + i;
		t0 = game[ "pml_hottp_" + side ][ i ];

		if ( isdefined( level.pml_hotused[ key ] ) || tp < t0 - 5 || tp > t0 + 1 )
		{
			continue;
		}

		pos = game[ "pml_hotpos_" + side ][ i ];

		if ( distance( self.origin, pos ) > 1000 || distance( self.origin, pos ) < 300 )
		{
			continue;
		}

		level.pml_hotused[ key ] = true;

		if ( randomint( 100 ) < 60 && self pml_nade( pos + ( 0, 0, 20 ), "frag" ) )
		{
			self BotBuiltinPrintConsole( "pml: " + self.name + " stop-nade at learned spot " + i + " (" + side + ") tp=" + int( tp ) );
		}

		return;
	}
}

/* Index of the bombsite where my team saw an enemy within the last 'age' seconds, or -1. */
pml_intel_site( age )
{
	if ( !isdefined( level.pml_intel ) || !isdefined( level.pml_intel[ self.team ] ) )
	{
		return -1;
	}

	e = level.pml_intel[ self.team ];

	if ( gettime() - e.time > age * 1000 )
	{
		return -1;
	}

	best = -1;
	bestd = 1500;

	for ( i = 0; i < level.bombzones.size; i++ )
	{
		d = distance2d( e.pos, level.bombzones[ i ].curorigin );

		if ( d < bestd )
		{
			bestd = d;
			best = i;
		}
	}

	return best;
}

pml_is_carrier()
{
	return isdefined( level.sdbomb ) && isdefined( level.sdbomb.carrier ) && level.sdbomb.carrier == self;
}

pml_dbg( role, site, rem )
{
	if ( !getdvarint( "pml_debug" ) )
	{
		return;
	}

	if ( isdefined( self.pml_dbgt ) && gettime() < self.pml_dbgt )
	{
		return;
	}

	self.pml_dbgt = gettime() + 3000;

	carrier = "none";

	if ( isdefined( level.sdbomb ) && isdefined( level.sdbomb.carrier ) )
	{
		carrier = level.sdbomb.carrier.name;
	}

	self BotBuiltinPrintConsole( "pml: dbg " + self.name + " " + role + " rem=" + int( rem ) + " d2site=" + int( distance2d( self.origin, site.curorigin ) ) + " carrier=" + carrier + " iscarrier=" + self pml_is_carrier() + " goal=" + self HasScriptGoal() + " hold=" + self.pml_hold + " speed=" + int( length( self getvelocity() ) ) + " stance=" + self getstance() );
}

pml_release_on_death()
{
	self endon( "disconnect" );
	num = self getentitynumber();
	self waittill( "death" );

	if ( isdefined( level.pml_claim ) )
	{
		level.pml_claim[ num ] = undefined;
	}

	self.pml_hold = false;
}

/*
	Round plan. level.* is reset on map_restart, so this is rebuilt every round.
*/
pml_plan()
{
	if ( isdefined( level.pml_plan ) )
	{
		return level.pml_plan;
	}

	p = spawnstruct();
	p.siteidx = randomint( level.bombzones.size );

	// conditioning: do not attack the same site three rounds in a row
	if ( !isdefined( game[ "pml_lastsite" ] ) )
	{
		game[ "pml_lastsite" ] = -1;
		game[ "pml_repeat" ] = 0;
		game[ "pml_hist" ] = [];

		for ( i = 0; i < level.bombzones.size; i++ )
		{
			game[ "pml_hist" ][ i ] = 0;
		}
	}

	if ( p.siteidx == game[ "pml_lastsite" ] && game[ "pml_repeat" ] >= 1 && level.bombzones.size > 1 )
	{
		p.siteidx = ( p.siteidx + 1 + randomint( level.bombzones.size - 1 ) ) % level.bombzones.size;
	}

	if ( p.siteidx == game[ "pml_lastsite" ] )
	{
		game[ "pml_repeat" ]++;
	}
	else
	{
		game[ "pml_repeat" ] = 0;
	}

	game[ "pml_lastsite" ] = p.siteidx;

	// round tempo: default build-up, delayed hit (later execute), or a fake at the other site first
	r = randomint( 100 );
	p.style = "default";

	if ( r < 20 )
	{
		p.style = "delay";
	}
	else if ( r < 45 && level.bombzones.size > 1 )
	{
		p.style = "fake";
	}

	p.fakeidx = ( p.siteidx + 1 ) % level.bombzones.size;

	// Seconds remaining on the round clock when the plant should COMPLETE.
	// Requested behaviour: plant inside the last 20-30 s of the round.
	p.deadline = 21 + randomint( 10 );

	p.defstep = 0;
	p.planttime = undefined;

	level.pml_plan = p;
	level.pml_claim = [];

	level thread pml_watch_plant();

	self BotBuiltinPrintConsole( "pml: plan site " + p.siteidx + " style " + p.style + " plantDeadline " + p.deadline + "s" );

	return p;
}

pml_watch_plant()
{
	level endon( "game_ended" );

	while ( !level.bombplanted )
	{
		wait 0.1;
	}

	level.pml_plan.planttime = gettime();

	// Stand-in for Promod's (private) defuse use-object: where the bomb is, its trigger, defuse time, in-use flag.
	proxy = spawnstruct();
	proxy.curorigin = level.sdbombmodel.origin;
	proxy.usetime = level.defusetime * 1000;
	proxy.inuse = false;
	proxy.trigger = undefined;
	bestd = 99999;

	for ( i = 0; i < level.bombzones.size; i++ )
	{
		z = level.bombzones[ i ];

		if ( isdefined( z.bombdefusetrig ) && distance( z.bombdefusetrig.origin, proxy.curorigin ) < bestd )
		{
			bestd = distance( z.bombdefusetrig.origin, proxy.curorigin );
			proxy.trigger = z.bombdefusetrig;
		}
	}

	level.defuseobject = proxy;
	level thread pml_track_defuse( proxy );

	if ( isdefined( level.defuseobject ) )
	{
		for ( i = 0; i < level.bombzones.size; i++ )
		{
			if ( distance( level.bombzones[ i ].curorigin, level.defuseobject.curorigin ) < 400 )
			{
				game[ "pml_hist" ][ i ]++;
			}
		}
	}

	rem = maps\mp\gametypes\_globallogic::gettimeremaining() / 1000;
	println( "pml: bomb planted" );
	logprint( "BWDBG;pml: bomb planted, round clock remaining at pause " + rem + "s\n" );
}

/* Keeps proxy.inuse true while a defender is holding the defuse button next to the bomb. */
pml_track_defuse( proxy )
{
	level endon( "game_ended" );
	level endon( "bomb_defused" );

	for ( ;; )
	{
		proxy.inuse = false;

		for ( i = 0; i < level.players.size; i++ )
		{
			p = level.players[ i ];

			if ( isdefined( p ) && isalive( p ) && isdefined( p.isdefusing ) && p.isdefusing && distance( p.origin, proxy.curorigin ) < 250 )
			{
				proxy.inuse = true;
			}
		}

		wait 0.1;
	}
}

/* Seconds left on the round clock. */
pml_timeleft()
{
	return maps\mp\gametypes\_globallogic::gettimeremaining() / 1000;
}

pml_timepassed()
{
	return maps\mp\gametypes\_globallogic::gettimepassed() / 1000;
}

/* Seconds left on the bomb after a plant. */
pml_bombleft()
{
	if ( !level.bombplanted || !isdefined( level.pml_plan ) || !isdefined( level.pml_plan.planttime ) )
	{
		return level.bombtimer;
	}

	return level.bombtimer - ( ( gettime() - level.pml_plan.planttime ) / 1000 );
}

pml_enemies_alive()
{
	n = 0;
	other = getotherteam( self.team );

	for ( i = 0; i < level.players.size; i++ )
	{
		p = level.players[ i ];

		if ( isdefined( p ) && isalive( p ) && p.team == other && p.sessionstate == "playing" )
		{
			n++;
		}
	}

	return n;
}

/* Alive teammate (not me) closer than dist to pos? Used for friendly-fire safety. */
pml_teammate_near( pos, dist )
{
	for ( i = 0; i < level.players.size; i++ )
	{
		p = level.players[ i ];

		if ( !isdefined( p ) || p == self || !isalive( p ) || p.team != self.team || p.sessionstate != "playing" )
		{
			continue;
		}

		if ( distance( p.origin, pos ) < dist )
		{
			return true;
		}
	}

	return false;
}

/* ---------------------------------------------------------------------------------------------
	Positions
--------------------------------------------------------------------------------------------- */

/*
	Picks a waypoint 'rmin..rmax' (2D) from 'center', optionally with a clear line to 'center',
	keeping 'minsep' away from teammates' claimed positions. Returns undefined if nothing fits.
*/
pml_pick_ring( center, rmin, rmax, needlos, minsep, anchor, anchormax )
{
	n = level.waypoints.size;

	if ( n < 1 )
	{
		return undefined;
	}

	start = randomint( n );
	step = 37;

	if ( n % 37 == 0 )
	{
		step = 41;
	}

	traces = 0;
	num = self getentitynumber();

	for ( k = 0; k < n; k++ )
	{
		idx = ( start + k * step ) % n;
		wp = level.waypoints[ idx ].origin;
		d = distance2d( wp, center );

		if ( d < rmin || d > rmax )
		{
			continue;
		}

		if ( isdefined( anchor ) && distance( wp, anchor ) > anchormax )
		{
			continue;
		}

		clash = false;

		for ( c = 0; c < 64; c++ )
		{
			if ( c == num || !isdefined( level.pml_claim[ c ] ) )
			{
				continue;
			}

			if ( distance( level.pml_claim[ c ], wp ) < minsep )
			{
				clash = true;
				break;
			}
		}

		if ( clash )
		{
			continue;
		}

		if ( needlos )
		{
			if ( traces >= 40 )
			{
				break;
			}

			traces++;

			if ( !bullettracepassed( wp + ( 0, 0, 60 ), center + ( 0, 0, 40 ), false, undefined ) )
			{
				continue;
			}
		}

		return wp;
	}

	return undefined;
}

/*
	Holds a position near 'center'. Re-picks only when 'key' changes or the dwell timer expires,
	so bots stay put (and look like they are holding an angle) instead of wandering.
*/
pml_hold( key, center, rmin, rmax, needlos, aim, dwellmin, dwellmax )
{
	if ( !isdefined( self.pml_key ) || self.pml_key != key || !isdefined( self.pml_pos ) || gettime() > self.pml_until )
	{
		anchor = self.pml_anchor;
		pos = undefined;

		if ( isdefined( anchor ) )
		{
			pos = self pml_pick_ring( center, rmin, rmax, needlos, 240, anchor, 650 );
		}

		if ( !isdefined( pos ) )
		{
			pos = self pml_pick_ring( center, rmin, rmax, needlos, 240 );
		}

		if ( !isdefined( pos ) && needlos )
		{
			pos = self pml_pick_ring( center, rmin, rmax, false, 160 );
		}

		if ( !isdefined( pos ) )
		{
			pos = self pml_pick_ring( center, 0, rmax + 600, false, 100 );
		}

		if ( !isdefined( pos ) )
		{
			pos = center;
		}

		self.pml_pos = pos;
		self.pml_key = key;
		self.pml_until = gettime() + int( 1000 * ( dwellmin + randomfloat( dwellmax - dwellmin ) ) );
		self.pml_arrived = false;
		level.pml_claim[ self getentitynumber() ] = pos;

		self.pml_hold = true;
		self SetScriptGoal( pos, 40 );
		self ClearScriptAimPos();
	}

	if ( !self.pml_arrived && distance2d( self.origin, self.pml_pos ) < 90 )
	{
		self.pml_arrived = true;

		if ( isdefined( aim ) )
		{
			self SetScriptAimPos( aim );
		}

		if ( randomint( 100 ) < 25 )
		{
			self maps\mp\bots\_bot_script::BotRandomStance();
		}
	}
}

/* ---------------------------------------------------------------------------------------------
	Grenades
--------------------------------------------------------------------------------------------- */

/*
	Throws a grenade of 'type' ("frag"/"flash"/"smoke") at 'target'. Returns true if thrown.
	Heuristic loft (aim above the target); unverified in-engine - see TEST_RESULTS.
*/
pml_nade( target, type )
{
	if ( gettime() < self.pml_nadeready )
	{
		return false;
	}

	weap = type + "_grenade_mp";

	if ( !self hasweapon( weap ) || !self getammocount( weap ) )
	{
		return false;
	}

	d = distance( self.origin, target );

	if ( d > 1000 || ( type == "frag" && d < 300 ) || ( type == "flash" && d < 200 ) )
	{
		return false;
	}

	// friendly fire is on in Promod: never throw onto/at a teammate
	radius = 300;

	if ( type == "smoke" )
	{
		radius = 0;
	}

	if ( radius > 0 && self pml_teammate_near( target, radius ) )
	{
		return false;
	}

	aimpos = target + ( 0, 0, 40 + d * 0.30 );

	if ( !bullettracepassed( self geteye(), aimpos, false, self ) )
	{
		return false;
	}

	self.pml_nadeready = gettime() + 3000;
	self SetScriptAimPos( aimpos );
	wait 0.6;

	ok = self maps\mp\bots\_bot_script::botThrowGrenade( weap, 0.05 );

	self ClearScriptAimPos();

	self BotBuiltinPrintConsole( "pml: " + self.name + " " + type + " thrown=" + ok + " dist=" + int( d ) + " rem=" + int( self pml_timeleft() ) );

	return ok;
}

/* ---------------------------------------------------------------------------------------------
	Attack
--------------------------------------------------------------------------------------------- */

pml_attack( plan )
{
	for ( ;; )
	{
		wait 0.25;

		self pml_note_sighting();
		self pml_stop_nades();

		if ( level.bombplanted )
		{
			self pml_postplant();
			continue;
		}

		site = level.bombzones[ plan.siteidx ];
		rem = self pml_timeleft();

		self pml_dbg( "atk", site, rem );

		if ( self pml_is_carrier() )
		{
			self pml_carrier( plan, site, rem );
			continue;
		}

		if ( self pml_fetch_bomb() )
		{
			continue;
		}

		self pml_support( plan, site, rem );
	}
}

/* The nearest alive attacking bot walks to a bomb that is on the ground. */
pml_fetch_bomb()
{
	b = level.sdbomb;

	if ( !isdefined( b ) || isdefined( b.carrier ) || level.multibomb )
	{
		return false;
	}

	mine = distance( self.origin, b.curorigin );

	for ( i = 0; i < level.players.size; i++ )
	{
		p = level.players[ i ];

		if ( !isdefined( p ) || p == self || !isalive( p ) || p.team != self.team || !isdefined( p.pers[ "isBot" ] ) )
		{
			continue;
		}

		if ( distance( p.origin, b.curorigin ) < mine )
		{
			return false;
		}
	}

	self.pml_hold = false;
	self.pml_key = undefined;
	self SetScriptGoal( b.curorigin + ( 0, 0, 5 ), 24 );
	return true;
}

pml_carrier( plan, site, rem )
{
	dist = distance2d( self.origin, site.curorigin );
	eta = ( dist / 170 ) * 1.3 + 1;
	enemies = self pml_enemies_alive();
	commit = self pml_eff_deadline( plan ) + 5 + eta + 1;

	if ( enemies == 0 )
	{
		commit = 9999;
	}

	if ( rem > commit )
	{
		// the carrier travels with the team and stays behind the entries until it is time
		self pml_stage( plan, site );
		return;
	}

	self pml_do_plant( plan, site, rem );
}

/*
	Playbook 7.5: numerical advantage converts the objective sooner, a deficit plays the clock.
	Base plant deadline (21-30 s) is kept in the common 'even' case.
*/
pml_eff_deadline( plan )
{
	adv = pml_alive_count( self.team ) - pml_alive_count( getotherteam( self.team ) );
	d = plan.deadline;

	if ( adv >= 3 )
	{
		d += 14;
	}
	else if ( adv <= -2 )
	{
		d -= 8;

		if ( d < 14 )
		{
			d = 14;
		}
	}

	if ( plan.style == "delay" )
	{
		d -= 4;

		if ( d < 14 )
		{
			d = 14;
		}
	}

	return d;
}

pml_stage( plan, site )
{
	tp = self pml_timepassed();
	center = site.curorigin;
	role = self.pml_role;

	// radii by role: E1 pushes closest, the anchor/bomb carrier hangs back
	fmin = 1200;
	fmax = 1800;
	smin = 600;
	smax = 1000;

	if ( role == "E2" )
	{
		fmin = 1300;
		fmax = 2000;
		smin = 700;
		smax = 1100;
	}
	else if ( role == "R1" )
	{
		fmin = 1400;
		fmax = 2000;
		smin = 750;
		smax = 1150;
	}
	else if ( role == "R2" )
	{
		fmin = 1700;
		fmax = 2400;
		smin = 900;
		smax = 1400;
	}

	self.pml_anchor = undefined;

	if ( tp < 12 )
	{
		self pml_hold( "fwd", center, fmin, fmax, false, undefined, 6, 10 );
	}
	else
	{
		self.pml_anchor = self pml_buddy_origin();
		self pml_hold( "set", center, smin, smax, false, center + ( 0, 0, 40 ), 12, 25 );
	}
}

pml_support( plan, site, rem )
{
	center = site.curorigin;
	dl = self pml_eff_deadline( plan );

	// snipers take a long angle on the site for the whole round
	if ( self.pml_role == "S" && rem > dl + 6 )
	{
		self pml_hold( "snipe", center, 800, 1500, true, center + ( 0, 0, 40 ), 20, 40 );
		return;
	}

	execat = dl + 22;

	if ( plan.style == "delay" )
	{
		execat = dl + 14;
	}

	if ( self pml_enemies_alive() == 0 )
	{
		execat = 9999;
	}

	// fake: E2 and R1 show pressure (smoke) at the other site, then rotate to the real one
	if ( plan.style == "fake" && ( self.pml_role == "E2" || self.pml_role == "R1" ) && rem > dl + 40 )
	{
		fsite = level.bombzones[ plan.fakeidx ];

		self.pml_anchor = undefined;
		self pml_hold( "fake", fsite.curorigin, 500, 900, true, fsite.curorigin + ( 0, 0, 40 ), 8, 12 );

		if ( !self.pml_faked && self pml_timepassed() > 28 && rem < dl + 52 )
		{
			self.pml_faked = true;
			self pml_nade( fsite.curorigin + ( 0, 0, 30 ), "smoke" );
		}

		return;
	}

	if ( rem > execat )
	{
		self pml_stage( plan, site );
		return;
	}

	// execute: flash the site from outside, then take entry positions with a view of the site.
	// Entry/support bots stagger their utility a little so nothing lands on the same tick.
	if ( !self.pml_flashed )
	{
		self.pml_flashed = true;
		wait randomfloat( 0.8 );
		self pml_nade( center + ( 0, 0, 30 ), "flash" );
		self pml_nade( center + ( 0, 0, 30 ), "smoke" );
	}

	self.pml_hold = false;
	self.pml_anchor = self pml_buddy_origin();
	self pml_hold( "exec", center, 120, 450, true, center + ( 0, 0, 40 ), 10, 15 );

	if ( self pml_timeleft() < dl + 8 && randomint( 100 ) < 8 )
	{
		self pml_nade( center, "frag" );
	}
}

pml_do_plant( plan, site, rem )
{
	if ( !isdefined( site ) )
	{
		return;
	}

	self.pml_hold = false;
	self.pml_key = undefined;
	self.bot_lock_goal = true;

	if ( !isdefined( self.pml_commit_t ) )
	{
		self.pml_commit_t = gettime();
		self BotBuiltinPrintConsole( "pml: " + self.name + " commit rem=" + int( rem ) + " dist=" + int( distance2d( self.origin, site.curorigin ) ) + " deadline=" + plan.deadline + " eff=" + self pml_eff_deadline( plan ) );
	}

	self SetScriptGoal( ( site.curorigin[ 0 ], site.curorigin[ 1 ], site.curorigin[ 2 ] + 5 ), 30 );
	self thread maps\mp\bots\_bot_script::bot_go_plant( site );

	event = self waittill_any_return( "goal", "bad_path", "new_goal" );

	if ( event != "new_goal" )
	{
		self ClearScriptGoal();
	}

	rem = self pml_timeleft();

	if ( event != "goal" || level.bombplanted || !self istouching( site.trigger ) || self inLastStand() || site isInUse() )
	{
		self.bot_lock_goal = false;
		wait 0.5;
		return;
	}

	// a human would not start planting into a fight unless the clock forces them to
	if ( self HasThreat() && rem > 14 )
	{
		self.bot_lock_goal = false;
		wait 0.5;
		return;
	}

	self BotBuiltinPrintConsole( "pml: " + self.name + " PLANT start, round clock remaining " + int( rem ) + "s, travel " + int( ( gettime() - self.pml_commit_t ) / 1000 ) + "s" );

	self maps\mp\bots\_bot_script::BotRandomStance();
	self SetScriptGoal( self.origin, 32 );
	self maps\mp\bots\_bot_script::bot_wait_stop_move();

	waitTime = ( site.usetime / 1000 ) + 1.0;
	self thread BotPressUse( waitTime );
	wait waitTime;

	self ClearScriptGoal();
	self.bot_lock_goal = false;

	if ( level.bombplanted )
	{
		self BotBuiltinPrintConsole( "pml: " + self.name + " PLANT done" );
	}
}

pml_postplant()
{
	site = level.defuseobject;

	if ( !isdefined( site ) )
	{
		wait 0.5;
		return;
	}

	center = site.curorigin;
	bt = pml_bombleft();
	sniper = isdefined( self.pers[ "class" ] ) && self.pers[ "class" ] == "sniper";

	// hearing: a defuse within earshot makes the closest attackers contest it
	heard = site isInUse() && distance2d( self.origin, center ) < 1400;

	if ( heard )
	{
		self.pml_hold = false;
		self pml_hold( "contest", center, 80, 350, true, center + ( 0, 0, 30 ), 3, 5 );

		if ( randomint( 100 ) < 35 )
		{
			self pml_nade( center, "frag" );
		}

		return;
	}

	if ( sniper )
	{
		self pml_hold( "ppsnipe", center, 800, 1500, true, center + ( 0, 0, 40 ), 12, 22 );
	}
	else
	{
		self pml_hold( "pp", center, 350, 800, true, center + ( 0, 0, 30 ), 10, 18 );
	}
}

/* ---------------------------------------------------------------------------------------------
	Defense
--------------------------------------------------------------------------------------------- */

pml_defend( plan )
{
	// split between sites; the extra player rotates around the middle
	n = level.bombzones.size;
	order = [];

	// opponent tendency (playbook 7.3 / 16.1): stack the site the attackers have actually hit more often
	stack = 0;

	for ( i = 1; i < n; i++ )
	{
		if ( game[ "pml_hist" ][ i ] > game[ "pml_hist" ][ stack ] )
		{
			stack = i;
		}
	}

	other = ( stack + 1 ) % n;
	order[ 0 ] = stack;
	order[ 1 ] = other;
	order[ 2 ] = n;
	order[ 3 ] = stack;
	order[ 4 ] = other;

	slot = order[ plan.defstep % order.size ];
	plan.defstep++;

	roamer = ( slot == n );

	if ( !roamer )
	{
		self.pml_site = level.bombzones[ slot ];
	}
	else
	{
		self.pml_site = level.bombzones[ randomint( n ) ];
	}

	for ( ;; )
	{
		wait 0.25;

		self pml_note_sighting();
		self pml_stop_nades();

		if ( level.bombplanted )
		{
			self pml_retake();
			continue;
		}

		self pml_defend_site( plan, roamer );
	}
}

pml_defend_site( plan, roamer )
{
	site = self.pml_site;
	sniper = isdefined( self.pers[ "class" ] ) && self.pers[ "class" ] == "sniper";

	// hearing: someone is planting on a site near me -> contest it with a grenade and a push
	for ( i = 0; i < level.bombzones.size; i++ )
	{
		z = level.bombzones[ i ];

		if ( z isInUse() && distance2d( self.origin, z.curorigin ) < 1600 )
		{
			self.pml_hold = false;
			self.pml_site = z;

			if ( randomint( 100 ) < 50 )
			{
				self pml_nade( z.curorigin, "frag" );
			}

			self pml_hold( "stop", z.curorigin, 100, 450, true, z.curorigin + ( 0, 0, 30 ), 3, 5 );
			return;
		}
	}

	if ( roamer )
	{
		// the roamer rotates on CONFIRMED team sightings near a site, otherwise drifts between sites
		seen = self pml_intel_site( 12 );

		if ( seen >= 0 && level.bombzones[ seen ] != self.pml_site )
		{
			self.pml_site = level.bombzones[ seen ];
			self.pml_nextrot = gettime() + 15000;
			site = self.pml_site;
		}
		else if ( !isdefined( self.pml_nextrot ) || gettime() > self.pml_nextrot )
		{
			self.pml_nextrot = gettime() + 20000 + randomint( 10000 );
			self.pml_site = level.bombzones[ randomint( level.bombzones.size ) ];
			site = self.pml_site;
		}
	}

	key = "def" + site.curorigin[ 0 ];

	if ( sniper )
	{
		self pml_hold( key + "s", site.curorigin, 800, 1500, true, site.curorigin + ( 0, 0, 40 ), 20, 40 );
	}
	else if ( roamer )
	{
		self pml_hold( key + "r", site.curorigin, 450, 900, true, site.curorigin + ( 0, 0, 40 ), 10, 20 );
	}
	else
	{
		self pml_hold( key, site.curorigin, 200, 650, true, site.curorigin + ( 0, 0, 40 ), 18, 35 );
	}
}

/*
	Retake: group up outside the site, then push together once the bomb timer says it is time:
	one flash, a defuser who goes in behind it, and the rest holding angles on the site.
*/
pml_retake()
{
	site = level.defuseobject;

	if ( !isdefined( site ) )
	{
		wait 0.5;
		return;
	}

	center = site.curorigin;
	bt = pml_bombleft();

	if ( bt < 7.5 )
	{
		// cannot finish a defuse any more; keep angles instead of running in
		self pml_hold( "late", center, 300, 900, true, center + ( 0, 0, 30 ), 5, 8 );
		return;
	}

	pushat = 28;

	if ( self pml_enemies_alive() == 0 )
	{
		pushat = 999;
	}

	if ( bt > pushat )
	{
		self pml_hold( "group", center, 700, 1100, false, center + ( 0, 0, 40 ), 8, 12 );
		return;
	}

	// choose a defuser: the closest alive defending bot (everyone computes the same answer)
	best = undefined;
	bestd = 99999;

	for ( i = 0; i < level.players.size; i++ )
	{
		p = level.players[ i ];

		if ( !isdefined( p ) || !isalive( p ) || p.team != self.team || p.sessionstate != "playing" || !isdefined( p.pers[ "isBot" ] ) )
		{
			continue;
		}

		d = distance( p.origin, center );

		if ( d < bestd )
		{
			bestd = d;
			best = p;
		}
	}

	if ( !self.pml_retakeflash )
	{
		self.pml_retakeflash = true;

		if ( isdefined( best ) && best != self && self pml_enemies_alive() > 0 )
		{
			self pml_nade( center + ( 0, 0, 30 ), "flash" );
		}
	}

	if ( isdefined( best ) && best == self )
	{
		self pml_do_defuse( site, bt );
		return;
	}

	self.pml_hold = false;
	self pml_hold( "cover", center, 150, 500, true, center + ( 0, 0, 30 ), 6, 10 );
}

pml_do_defuse( site, bt )
{
	self.pml_hold = false;
	self.pml_key = undefined;
	self.bot_lock_goal = true;

	self SetScriptGoal( ( site.curorigin[ 0 ], site.curorigin[ 1 ], site.curorigin[ 2 ] + 5 ), 30 );
	self thread maps\mp\bots\_bot_script::bot_go_defuse( site );

	event = self waittill_any_return( "goal", "bad_path", "new_goal" );

	if ( event != "new_goal" )
	{
		self ClearScriptGoal();
	}

	bt = pml_bombleft();

	if ( event != "goal" || !level.bombplanted || !self istouching( site.trigger ) || self inLastStand() )
	{
		self.bot_lock_goal = false;
		wait 0.5;
		return;
	}

	if ( self HasThreat() && bt > 16 )
	{
		self.bot_lock_goal = false;
		wait 0.5;
		return;
	}

	self BotBuiltinPrintConsole( "pml: " + self.name + " DEFUSE start, bomb remaining " + int( bt ) + "s" );

	self maps\mp\bots\_bot_script::BotRandomStance();
	self SetScriptGoal( self.origin, 32 );
	self maps\mp\bots\_bot_script::bot_wait_stop_move();

	waitTime = ( site.usetime / 1000 ) + 1.0;
	self thread BotPressUse( waitTime );
	wait waitTime;

	self ClearScriptGoal();
	self.bot_lock_goal = false;
}

/* ---------------------------------------------------------------------------------------------
	Class composition
--------------------------------------------------------------------------------------------- */

/*
	Team-aware class pick that honours Promod's own limits (verifyClassChoice) and aims for the
	default roster: 2 assault, 2 specops, 1 sniper.
*/
pml_pick_team_class( upcoming, avoid )
{
	counts = [];
	counts[ "assault" ] = 0;
	counts[ "specops" ] = 0;
	counts[ "sniper" ] = 0;
	counts[ "demolitions" ] = 0;

	for ( i = 0; i < level.players.size; i++ )
	{
		p = level.players[ i ];

		if ( !isdefined( p ) || p == self || p.team != self.pers[ "team" ] || !isdefined( p.pers[ "class" ] ) )
		{
			continue;
		}

		c = p.pers[ "class" ];

		if ( isdefined( counts[ c ] ) )
		{
			counts[ c ]++;
		}
	}

	want = [];
	want[ 0 ] = "assault";
	want[ 1 ] = "specops";
	want[ 2 ] = "sniper";

	target = [];
	target[ "assault" ] = 2;
	target[ "specops" ] = 2;
	target[ "sniper" ] = 1;

	// With a human on the team, bots leave one limited slot open (alternating sniper / second specops
	// each rotation block) so the human can switch to a class the bots would otherwise hold.
	reserved = self pml_reserved_class( upcoming );

	if ( reserved != "" )
	{
		target[ reserved ]--;
	}

	// fill the biggest shortfall first; ties go to the earlier role
	best = "";
	bestgap = 0;

	for ( i = 0; i < want.size; i++ )
	{
		c = want[ i ];
		gap = target[ c ] - counts[ c ];

		if ( isdefined( avoid ) && c == avoid )
		{
			continue;
		}

		if ( gap > bestgap && self maps\mp\gametypes\_promod::verifyClassChoice( self.pers[ "team" ], c ) )
		{
			best = c;
			bestgap = gap;
		}
	}

	if ( best != "" )
	{
		return best;
	}

	// extra players beyond the 5-man roster: assault (no class cap)
	if ( self maps\mp\gametypes\_promod::verifyClassChoice( self.pers[ "team" ], "assault" ) )
	{
		return "assault";
	}

	return "";
}

/*
	Sends the legal Promod grenade-loadout response for the chosen class. Assault/specops carry
	flashes (entry/support); snipers carry smoke.
*/
pml_grenade_for_class( cls )
{
	if ( cls == "sniper" )
	{
		return "smoke_grenade";
	}

	return "flash_grenade";
}

/* Rotation block (rounds) after which bots re-pick classes; 0 disables. */
pml_rotate_rounds()
{
	if ( getdvar( "pml_class_rotate" ) == "" )
	{
		return 2;
	}

	return getdvarint( "pml_class_rotate" );
}

pml_rounds_played()
{
	if ( !isdefined( game[ "roundsplayed" ] ) )
	{
		return 0;
	}

	return game[ "roundsplayed" ];
}

/* Class the bots keep free for human teammates this rotation block ("" = none). */
pml_reserved_class( upcoming )
{
	if ( getdvar( "pml_reserve_for_humans" ) != "" && !getdvarint( "pml_reserve_for_humans" ) )
	{
		return "";
	}

	humans = 0;

	for ( i = 0; i < level.players.size; i++ )
	{
		p = level.players[ i ];

		if ( !isdefined( p ) || p.team != self.pers[ "team" ] || isdefined( p.pers[ "isBot" ] ) )
		{
			continue;
		}

		humans++;

		if ( isdefined( p.pers[ "class" ] ) && ( p.pers[ "class" ] == "sniper" || p.pers[ "class" ] == "specops" || p.pers[ "class" ] == "demolitions" ) )
		{
			return "";
		}
	}

	if ( humans == 0 )
	{
		return "";
	}

	rot = pml_rotate_rounds();
	rp = pml_rounds_played();

	if ( upcoming )
	{
		rp++;
	}

	epoch = 0;

	if ( rot > 0 )
	{
		epoch = int( rp / rot );
	}

	if ( epoch % 2 == 0 )
	{
		return "sniper";
	}

	return "specops";
}

