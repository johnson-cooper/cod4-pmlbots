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

	self thread pml_release_on_death();

	// short, per-bot "reaction" so five bots do not move on the same frame
	wait 0.2 + randomfloat( 0.8 );

	if ( self.team == game[ "attackers" ] )
	{
		self pml_attack( plan );
	}
	else
	{
		self pml_defend( plan );
	}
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

	self.pml_dbgt = gettime() + 10000;

	carrier = "none";

	if ( isdefined( level.sdbomb ) && isdefined( level.sdbomb.carrier ) )
	{
		carrier = level.sdbomb.carrier.name;
	}

	self BotBuiltinPrintConsole( "pml: dbg " + self.name + " " + role + " rem=" + int( rem ) + " d2site=" + int( distance2d( self.origin, site.curorigin ) ) + " carrier=" + carrier + " iscarrier=" + self pml_is_carrier() + " goal=" + self HasScriptGoal() + " hold=" + self.pml_hold );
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

	// Seconds remaining on the round clock when the plant should COMPLETE.
	// Requested behaviour: plant inside the last 20-30 s of the round.
	p.deadline = 21 + randomint( 10 );

	p.defstep = 0;
	p.planttime = undefined;

	level.pml_plan = p;
	level.pml_claim = [];

	level thread pml_watch_plant();

	self BotBuiltinPrintConsole( "pml: plan site " + p.siteidx + " plantDeadline " + p.deadline + "s" );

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
	rem = maps\mp\gametypes\_globallogic::gettimeremaining() / 1000;
	println( "pml: bomb planted" );
	logprint( "BWDBG;pml: bomb planted, round clock remaining at pause " + rem + "s\n" );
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
pml_pick_ring( center, rmin, rmax, needlos, minsep )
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
		pos = self pml_pick_ring( center, rmin, rmax, needlos, 160 );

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
	eta = ( dist / 190 ) * 1.15;
	enemies = self pml_enemies_alive();
	commit = plan.deadline + 5 + eta + 1;

	if ( enemies == 0 )
	{
		commit = 9999;
	}

	if ( rem > commit )
	{
		// travel with the team and wait at a safe staging distance
		self pml_stage( plan, site, "carry" );
		return;
	}

	self pml_do_plant( plan, site, rem );
}

pml_stage( plan, site, role )
{
	tp = self pml_timepassed();
	center = site.curorigin;

	if ( tp < 12 )
	{
		self pml_hold( "fwd", center, 1300, 2000, false, undefined, 6, 10 );
	}
	else
	{
		self pml_hold( "set", center, 650, 1100, false, center + ( 0, 0, 40 ), 12, 25 );
	}
}

pml_support( plan, site, rem )
{
	center = site.curorigin;

	// snipers take a long angle on the site for the whole round
	if ( isdefined( self.pers[ "class" ] ) && self.pers[ "class" ] == "sniper" )
	{
		if ( rem > plan.deadline + 6 )
		{
			self pml_hold( "snipe", center, 800, 1500, true, center + ( 0, 0, 40 ), 20, 40 );
			return;
		}
	}

	execat = plan.deadline + 22;

	if ( self pml_enemies_alive() == 0 )
	{
		execat = 9999;
	}

	if ( rem > execat )
	{
		self pml_stage( plan, site, "support" );
		return;
	}

	// execute: flash the site from outside, then take entry positions with a view of the site
	if ( !self.pml_flashed )
	{
		self.pml_flashed = true;
		self pml_nade( center + ( 0, 0, 30 ), "flash" );
		self pml_nade( center + ( 0, 0, 30 ), "smoke" );
	}

	self.pml_hold = false;
	self pml_hold( "exec", center, 120, 450, true, center + ( 0, 0, 40 ), 10, 15 );

	if ( self pml_timeleft() < plan.deadline + 8 && randomint( 100 ) < 8 )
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

	self BotBuiltinPrintConsole( "pml: " + self.name + " PLANT start, round clock remaining " + int( rem ) + "s" );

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
	slot = plan.defstep % ( n + 1 );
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
		// drift between sites so the roamer is a mid presence that can rotate; pick a site every ~25 s
		if ( !isdefined( self.pml_nextrot ) || gettime() > self.pml_nextrot )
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

		if ( isdefined( best ) && best != self )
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
pml_pick_team_class()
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

	// fill the biggest shortfall first; ties go to the earlier role
	best = "";
	bestgap = 0;

	for ( i = 0; i < want.size; i++ )
	{
		c = want[ i ];
		gap = target[ c ] - counts[ c ];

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
