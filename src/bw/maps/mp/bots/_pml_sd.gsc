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
	self.pml_inplace = false;
	self.pml_fetchpos = undefined;
	self.pml_nofetch = undefined;
	self.pml_push_t = undefined;
	self.pml_pushdone = undefined;
	self.pml_stoped = false;
	self.pml_lastreloc = undefined;
	self.pml_avoid = undefined;
	self.pml_revealed = undefined;
	self.pml_site = undefined;
	self.pml_flashed = false;
	self.pml_retakeflash = false;

	self.pml_faked = false;
	self.pml_commit_t = undefined;
	self.pml_anchor = undefined;
	self.pml_role = self pml_assign_role();

	self thread pml_release_on_death();
	self thread pml_telemetry();
	self thread pml_nearsite_log();
	self thread pml_watchdog();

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

/*
	Anti-stuck safety net (runs for every bot, every second). A bot that has somewhere to be (a script goal
	more than 130 units away), is not fighting and is not planting/defusing, but has moved less than 45
	units for several seconds, is recovered in escalating steps:
	  3 s  restart the walk and jump         6 s  learn the blocked link, side-step along the widest free direction
	  12 s give the position up (re-pick a different hold / drop an unreachable bomb)
	  22 s last resort: step to the closest waypoint that is nearer the goal (logged; never used silently)
	Every step is logged as "pml: watchdog ..." so test runs can count them.
*/
pml_watchdog()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );

	last = self.origin;
	lastt = gettime();
	stage = 0;
	bestd = 99999;
	bestt = gettime();
	lastgoal = undefined;
	wander = false;
	prevo = self.origin;

	for ( ;; )
	{
		wait 1;

		if ( !isdefined( self.bot ) || pml_timepassed() <= 0 )
		{
			last = self.origin;
			lastt = gettime();
			stage = 0;
			bestd = 99999;
			bestt = gettime();
			wander = false;
			continue;
		}

		goal = self.bot.script_goal;
		busy = ( self isPlanting() || self isDefusing() || isdefined( self.bot.target ) || self.bot.isfrozen || self.bot.isreloading );
		need = ( isdefined( goal ) && !busy && distance( self.origin, goal ) > 130 );

		// no-progress detector: a bot that keeps moving but never gets closer to its goal (circling a bad link)
		if ( !need || !isdefined( lastgoal ) || distance( goal, lastgoal ) > 20 )
		{
			bestd = 99999;
			bestt = gettime();
			wander = false;
			lastgoal = undefined;

			if ( need )
			{
				lastgoal = goal;
			}
		}

		if ( need )
		{
			gd = distance( self.origin, goal );

			if ( gd < bestd - 80 )
			{
				bestd = gd;
				bestt = gettime();
				self.pml_stall = undefined;

				if ( wander )
				{
					wander = false;
					last = self.origin;
					lastt = gettime();
					stage = 0;
				}
			}
			else if ( !wander && gettime() - bestt >= 14000 )
			{
				wander = true;
				lastt = gettime() - 3000;
				stage = 0;
				self BotBuiltinPrintConsole( "pml: watchdog wander (no progress) " + self.name );
			}
		}

		// which link is the bot struggling on? sample it whenever the bot is nearly still while it has somewhere to be
		if ( need && distance( self.origin, prevo ) < 60 )
		{
			self pml_stall_note( self.bot.last_next_wp, self.bot.next_wp );
		}

		prevo = self.origin;

		if ( !need || ( distance( self.origin, last ) > 45 && !wander ) )
		{
			if ( !need )
			{
				self.pml_stall = undefined;
			}

			last = self.origin;
			lastt = gettime();
			stage = 0;
			continue;
		}

		stuck = ( gettime() - lastt ) / 1000;

		if ( stuck >= 3 && stage < 1 )
		{
			stage = 1;

			if ( isdefined( self.bot.last_next_wp ) && self.bot.last_next_wp >= 0 )
			{
				self.pml_link_a = self.bot.last_next_wp;
			}

			self.bot.last_next_wp = -1;
			self.bot.last_second_next_wp = -1;
			self notify( "kill_goal" );
			self thread maps\mp\bots\_bot_internal::jump();
			self BotBuiltinPrintConsole( "pml: watchdog 1 restart walk " + self.name );
		}
		else if ( stuck >= 6 && stage < 2 )
		{
			stage = 2;
			self pml_learn_blocked_link();
			dir = self maps\mp\bots\_bot_internal::getRandomLargestStafe( 1 );
			self maps\mp\bots\_bot_internal::botSetMoveTo( dir );
			self thread maps\mp\bots\_bot_internal::doMantle();
			self BotBuiltinPrintConsole( "pml: watchdog 2 side-step " + self.name );
		}
		else if ( stuck >= 12 && stage < 3 )
		{
			stage = 3;
			pml_note_badgoal( goal );
			self.pml_avoid = goal;
			self.pml_key = undefined;
			self.pml_hold = false;
			self.pml_nofetch = gettime() + 30000;
			self.pml_fetchpos = undefined;
			self.bot.last_next_wp = -1;
			self.bot.last_second_next_wp = -1;
			self ClearScriptGoal();

			// a bot that gives up twice within 70 s is trapped (ramp / pocket): lift it out instead of retrying the same route
			if ( isdefined( self.pml_gu_t ) && gettime() - self.pml_gu_t < 70000 )
			{
				self pml_relocate( goal );
			}

			self.pml_gu_t = gettime();
			self BotBuiltinPrintConsole( "pml: watchdog 3 gives up goal " + self.name + " role " + self.pml_role + " at " + int( self.origin[ 0 ] ) + "," + int( self.origin[ 1 ] ) + "," + int( self.origin[ 2 ] ) );
		}
		else if ( stuck >= 22 && stage < 4 )
		{
			stage = 4;
			self pml_relocate( goal );
			lastt = gettime();
			stage = 0;
			wander = false;
			bestd = 99999;
			bestt = gettime();
		}
	}
}

/* Last resort: put a trapped bot on the closest waypoint (120-450 away) that is clearly nearer its goal. Always logged. */
pml_relocate( goal )
{
	best = undefined;
	bd = 99999999;

	for ( i = 0; i < level.waypoints.size; i++ )
	{
		w = level.waypoints[ i ].origin;

		if ( distance( w, self.origin ) < 120 || distance( w, self.origin ) > 450 )
		{
			continue;
		}

		d = distance( w, goal );

		if ( d < bd && d < distance( self.origin, goal ) - 100 )
		{
			bd = d;
			best = w;
		}
	}

	if ( isdefined( best ) )
	{
		self setorigin( best + ( 0, 0, 4 ) );
		self BotBuiltinPrintConsole( "pml: watchdog 4 relocate " + self.name );
	}
}

/*
	Hold spots that bots could not reach (watchdog gave up on them) are remembered for the rest of the match
	and never picked again. PMLG lines in the log let a test run turn confirmed spots into permanent data.
*/
pml_note_badgoal( g )
{
	if ( !isdefined( game[ "pml_badgoal" ] ) )
	{
		game[ "pml_badgoal" ] = [];
	}

	if ( game[ "pml_badgoal" ].size >= 24 || pml_is_badgoal( g ) )
	{
		return;
	}

	game[ "pml_badgoal" ][ game[ "pml_badgoal" ].size ] = g;
	logprint( "PMLG;" + getdvar( "mapname" ) + ";" + int( g[ 0 ] ) + ";" + int( g[ 1 ] ) + ";" + int( g[ 2 ] ) + "\n" );
}

pml_is_badgoal( wp )
{
	if ( !isdefined( game[ "pml_badgoal" ] ) )
	{
		return false;
	}

	for ( i = 0; i < game[ "pml_badgoal" ].size; i++ )
	{
		if ( distance( game[ "pml_badgoal" ][ i ], wp ) < 130 )
		{
			return true;
		}
	}

	return false;
}

/*
	A bot that cannot get through the link it is walking for 6 s has found a bad waypoint link (a ledge it
	cannot mantle, a prop, a clip brush). The link is dropped for the rest of the match so A* routes
	around it; the log line (PMLX) lets a test run turn confirmed links into permanent waypoint fixes.
	Never removes a link that would disconnect its two ends, and never more than 14 per map.
*/
pml_learn_blocked_link()
{
	b = self.bot.next_wp;
	sa = -1;
	st = self pml_stall_best();

	if ( isdefined( st ) )
	{
		sa = st[ 0 ];
		b = st[ 1 ];
	}

	if ( !isdefined( b ) || b < 0 )
	{
		return;
	}

	if ( !isdefined( game[ "pml_bad" ] ) )
	{
		game[ "pml_bad" ] = [];
	}

	if ( game[ "pml_bad" ].size >= 90 )
	{
		return;
	}

	a = self.bot.last_next_wp;

	if ( sa >= 0 )
	{
		a = sa;
	}

	if ( ( !isdefined( a ) || a < 0 || a == b ) && isdefined( self.pml_link_a ) && self.pml_link_a != b && pml_link_exists( self.pml_link_a, b ) )
	{
		a = self.pml_link_a;
	}

	if ( !isdefined( a ) || a < 0 || a == b )
	{
		a = -1;
		bd = 99999;
		ch = level.waypoints[ b ].children;

		for ( i = 0; i < ch.size; i++ )
		{
			d = distance( self.origin, level.waypoints[ ch[ i ] ].origin );

			if ( d < bd )
			{
				bd = d;
				a = ch[ i ];
			}
		}
	}

	if ( a < 0 )
	{
		return;
	}

	if ( !pml_link_exists( a, b ) )
	{
		return;
	}

	pml_cut_link( a, b );

	// a stall is often just a fight or a crowd, so only cut a link that has a short alternative. Cutting the only short
	// way (e.g. the stairs up to a bombsite) sent every carrier on a long detour or made the site unreachable
	hops = pml_hops( a, b, 8 );

	if ( hops < 0 )
	{
		// no short alternative (or it would split the graph): put it back
		level.waypoints[ a ].children[ level.waypoints[ a ].children.size ] = b;
		level.waypoints[ b ].children[ level.waypoints[ b ].children.size ] = a;
		return;
	}

	game[ "pml_bad" ][ game[ "pml_bad" ].size ] = a * 1000 + b;
	self BotBuiltinPrintConsole( "pml: learned blocked link " + a + "-" + b + " near " + int( self.origin[ 0 ] ) + "," + int( self.origin[ 1 ] ) + "," + int( self.origin[ 2 ] ) );
	logprint( "PMLX;" + getdvar( "mapname" ) + ";" + a + ";" + b + ";" + int( self.origin[ 0 ] ) + ";" + int( self.origin[ 1 ] ) + ";" + int( self.origin[ 2 ] ) + "\n" );
}

/* Counts how often the bot was nearly still on each waypoint link; the most frequent one is the likely blocked link. */
pml_stall_note( a, b )
{
	if ( !isdefined( a ) || !isdefined( b ) || a < 0 || b < 0 || a == b )
	{
		return;
	}

	if ( !isdefined( self.pml_stall ) )
	{
		self.pml_stall = [];
	}

	key = a * 1000 + b;
	cnt = 0;

	if ( isdefined( self.pml_stall[ "" + key ] ) )
	{
		cnt = self.pml_stall[ "" + key ];
	}

	self.pml_stall[ "" + key ] = cnt + 1;
	self.pml_stall_last = key;
}

pml_stall_best()
{
	if ( !isdefined( self.pml_stall ) || !isdefined( self.pml_stall_last ) )
	{
		return undefined;
	}

	// keys are few (a stuck bot walks one or two links); scan the ones the bot can have touched
	best = undefined;
	bc = 1;
	keys = getarraykeys( self.pml_stall );

	for ( i = 0; i < keys.size; i++ )
	{
		c = self.pml_stall[ keys[ i ] ];

		if ( c > bc )
		{
			bc = c;
			best = int( keys[ i ] );
		}
	}

	if ( !isdefined( best ) )
	{
		return undefined;
	}

	r = [];
	r[ 0 ] = int( best / 1000 );
	r[ 1 ] = best - r[ 0 ] * 1000;
	return r;
}

pml_link_exists( a, b )
{
	ch = level.waypoints[ a ].children;

	for ( i = 0; i < ch.size; i++ )
	{
		if ( ch[ i ] == b )
		{
			return true;
		}
	}

	return false;
}

pml_cut_link( a, b )
{
	na = [];
	nb = [];

	for ( i = 0; i < level.waypoints[ a ].children.size; i++ )
	{
		if ( level.waypoints[ a ].children[ i ] != b )
		{
			na[ na.size ] = level.waypoints[ a ].children[ i ];
		}
	}

	for ( i = 0; i < level.waypoints[ b ].children.size; i++ )
	{
		if ( level.waypoints[ b ].children[ i ] != a )
		{
			nb[ nb.size ] = level.waypoints[ b ].children[ i ];
		}
	}

	level.waypoints[ a ].children = na;
	level.waypoints[ b ].children = nb;
}

/* Breadth-first: number of links needed to get from a to b, or -1 if it takes more than maxhops. */
pml_hops( a, b, maxhops )
{
	depth = [];
	queue = [];
	queue[ 0 ] = a;
	depth[ a ] = 0;
	head = 0;

	while ( head < queue.size )
	{
		cur = queue[ head ];
		head++;

		if ( cur == b )
		{
			return depth[ cur ];
		}

		if ( depth[ cur ] >= maxhops )
		{
			continue;
		}

		ch = level.waypoints[ cur ].children;

		for ( i = 0; i < ch.size; i++ )
		{
			if ( !isdefined( depth[ ch[ i ] ] ) )
			{
				depth[ ch[ i ] ] = depth[ cur ] + 1;
				queue[ queue.size ] = ch[ i ];
			}
		}
	}

	return -1;
}

/* Walking distance along the waypoint graph from the bot to a point (cached for 2 s; falls back to a straight-line guess). */
pml_path_dist( goal )
{
	if ( isdefined( self.pml_pd_t ) && gettime() - self.pml_pd_t < 2000 && isdefined( self.pml_pd ) )
	{
		return self.pml_pd;
	}

	d = distance2d( self.origin, goal ) * 1.4;
	path = maps\mp\bots\_bot_utility::AStarSearch( self.origin, goal, undefined, false );

	if ( isdefined( path ) && path.size > 0 )
	{
		last = path.size - 1;
		d = distance( self.origin, level.waypoints[ path[ last ] ].origin );

		for ( i = last; i > 0; i-- )
		{
			d += distance( level.waypoints[ path[ i ] ].origin, level.waypoints[ path[ i - 1 ] ].origin );
		}

		d += distance( level.waypoints[ path[ 0 ] ].origin, goal );
	}

	self.pml_pd_end = -1;

	if ( isdefined( path ) && path.size > 0 )
	{
		self.pml_pd_end = path[ 0 ];
	}

	self.pml_pd = d;
	self.pml_pd_t = gettime();

	return d;
}

/* Breadth-first: can b still be reached from a? */
pml_reachable( a, b )
{
	seen = [];
	queue = [];
	queue[ 0 ] = a;
	seen[ a ] = true;
	head = 0;

	while ( head < queue.size )
	{
		cur = queue[ head ];
		head++;

		if ( cur == b )
		{
			return true;
		}

		ch = level.waypoints[ cur ].children;

		for ( i = 0; i < ch.size; i++ )
		{
			if ( !isdefined( seen[ ch[ i ] ] ) )
			{
				seen[ ch[ i ] ] = true;
				queue[ queue.size ] = ch[ i ];
			}
		}
	}

	return false;
}

/* Re-apply the links learned earlier in this match (level.waypoints is rebuilt every round). */
pml_apply_badlinks()
{
	if ( !isdefined( game[ "pml_bad" ] ) )
	{
		return;
	}

	for ( i = 0; i < game[ "pml_bad" ].size; i++ )
	{
		a = int( game[ "pml_bad" ][ i ] / 1000 );
		b = game[ "pml_bad" ][ i ] - a * 1000;

		if ( pml_link_exists( a, b ) )
		{
			pml_cut_link( a, b );
		}
	}
}

/*
	Movement telemetry for stuck / loop / spin analysis (scripts/analyze_motion.py). Off unless dvar
	pml_telemetry is 1. One games_mp.log line per living bot per second. Reads only the bot's own state.
*/
pml_telemetry()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );

	if ( !getdvarint( "pml_telemetry" ) )
	{
		return;
	}

	for ( ;; )
	{
		wait 1;

		if ( !isdefined( level.pml_mapdump ) )
		{
			level.pml_mapdump = true;
			bo = ( 0, 0, 0 );

			if ( isdefined( level.sdbomb ) )
			{
				bo = level.sdbomb.curorigin;
			}

			msg = "PMLB;" + getdvar( "mapname" ) + ";bomb;" + int( bo[ 0 ] ) + ";" + int( bo[ 1 ] ) + ";" + int( bo[ 2 ] );

			for ( z = 0; z < level.bombzones.size; z++ )
			{
				zo = level.bombzones[ z ].curorigin;
				msg = msg + ";site" + z + ";" + int( zo[ 0 ] ) + ";" + int( zo[ 1 ] ) + ";" + int( zo[ 2 ] );
			}

			logprint( msg + "\n" );
		}

		goald = -1;

		if ( isdefined( self.bot.script_goal ) )
		{
			goald = int( distance( self.origin, self.bot.script_goal ) );
		}

		tgt = 0;

		if ( isdefined( self.bot.target ) )
		{
			tgt = 1;
		}

		key = "-";

		if ( isdefined( self.pml_key ) )
		{
			key = self.pml_key;
		}

		arr = 0;

		if ( isdefined( self.pml_arrived ) && self.pml_arrived )
		{
			arr = 1;
		}

		hold = 0;

		if ( self.pml_hold )
		{
			hold = 1;
		}

		act = 0;

		if ( self isPlanting() || self isDefusing() )
		{
			act = 1;
		}

		ang = self getplayerangles();
		v = self getvelocity();
		o = self.origin;

		logprint( "PMLT;" + gettime() + ";" + self.name + ";" + self.team + ";" + self.pml_role + ";" + int( o[ 0 ] ) + ";" + int( o[ 1 ] ) + ";" + int( o[ 2 ] ) + ";" + int( length( v ) ) + ";" + int( ang[ 1 ] ) + ";" + goald + ";" + tgt + ";" + hold + ";" + arr + ";" + act + ";" + key + ";" + self getstance() + ";" + int( pml_timepassed() ) + ";" + self.bot.next_wp + ";" + self.bot.last_next_wp + ";" + getNearestWaypoint( self.origin ) + "\n" );
	}
}

/*
	Fast (4 Hz) view-angle / aim-state log for a bot within 350 units of a bombsite. Used to diagnose bots that reach a site
	and then spin or stare at the sky. Off unless pml_telemetry is 1.
*/
pml_nearsite_log()
{
	self endon( "death" );
	self endon( "disconnect" );
	level endon( "game_ended" );

	if ( !getdvarint( "pml_telemetry" ) )
	{
		return;
	}

	for ( ;; )
	{
		wait 0.25;

		if ( !isdefined( level.bombzones ) )
		{
			continue;
		}

		near = -1;

		for ( z = 0; z < level.bombzones.size; z++ )
		{
			if ( distance2d( self.origin, level.bombzones[ z ].curorigin ) < 350 )
			{
				near = z;
			}
		}

		if ( near < 0 )
		{
			continue;
		}

		site = level.bombzones[ near ];
		ang = self getplayerangles();
		aimd = -1;

		if ( isdefined( self.bot.script_aimpos ) )
		{
			aimd = int( distance( self geteye(), self.bot.script_aimpos ) );
		}

		tg = -1;

		if ( isdefined( self.bot.towards_goal ) )
		{
			tg = int( distance( self geteye(), self.bot.towards_goal + ( 0, 0, self getEyeHeight() ) ) );
		}

		use = 0;

		if ( self isPlanting() || self isDefusing() )
		{
			use = 1;
		}

		tgt = 0;

		if ( isdefined( self.bot.target ) )
		{
			tgt = 1;
		}

		logprint( "PMLN;" + gettime() + ";" + self.name + ";" + self.team + ";" + int( distance2d( self.origin, site.curorigin ) ) + ";" + int( ang[ 0 ] ) + ";" + int( ang[ 1 ] ) + ";" + int( length( self getvelocity() ) ) + ";" + self getstance() + ";" + self istouching( site.trigger ) + ";" + use + ";aim=" + aimd + ";tg=" + tg + ";nwp=" + self.bot.next_wp + ";" + self.bot.second_next_wp + ";tgt=" + tgt + ";sg=" + self HasScriptGoal() + ";bp=" + level.bombplanted + ";busy=" + isdefined( self.pml_usebusy_until ) + "\n" );
	}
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
	level thread pml_bomb_watch();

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

	// Playbook map plays (see _pml_maps.gsc profiles and docs/MAP_PLAYS.md): weighted per map, conditioned
	// on how the previous round with the same play went (a failed opening is not repeated blindly).
	prof = maps\mp\bots\_pml_maps::pml_profile();
	pml_judge_last_round();

	ai = maps\mp\bots\_pml_maps::pml_pick_weighted( prof.aplays, prof.aw, "pml_Aname", "pml_Afail" );
	p.play = prof.aplays[ ai ];
	p.playid = prof.aid[ ai ];

	di = maps\mp\bots\_pml_maps::pml_pick_weighted( prof.dplays, prof.dw, "pml_Dname", "pml_Dfail" );
	p.dplay = prof.dplays[ di ];
	p.dplayid = prof.did[ di ];

	game[ "pml_Aname" ] = p.play;
	game[ "pml_Dname" ] = p.dplay;
	game[ "pml_Ateam" ] = game[ "attackers" ];
	game[ "pml_Dteam" ] = game[ "defenders" ];

	// "style" keeps the older tempo vocabulary the rest of the brain uses
	p.style = "default";

	if ( p.play == "delay" )
	{
		p.style = "delay";
	}
	else if ( p.play == "fake" && level.bombzones.size > 1 )
	{
		p.style = "fake";
	}

	p.lurk = false;

	if ( ( p.play == "default" || p.play == "split" || p.play == "fast" ) && randomint( 100 ) < 35 )
	{
		p.lurk = true;
	}

	p.smokethrown = false;
	p.adapted = false;
	p.split_go = false;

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
	self BotBuiltinPrintConsole( "pml: play ATT " + p.play + " " + p.playid + " lurk=" + p.lurk + " | DEF " + p.dplay + " " + p.dplayid + " map " + prof.map );
	pml_apply_badlinks();
	maps\mp\bots\_pml_maps::pml_lanes_start();

	return p;
}

/*
	Conditioning (playbook 7.3): did the plays used last round work? Compares round wins since the last
	plan. A failed play counts up; a won round clears it.
*/
pml_judge_last_round()
{
	if ( !isdefined( game[ "roundswon" ] ) )
	{
		return;
	}

	if ( isdefined( game[ "pml_Ateam" ] ) && isdefined( game[ "pml_Awon" ] ) )
	{
		if ( game[ "roundswon" ][ game[ "pml_Ateam" ] ] > game[ "pml_Awon" ] )
		{
			game[ "pml_Afail" ] = 0;
		}
		else
		{
			if ( !isdefined( game[ "pml_Afail" ] ) )
			{
				game[ "pml_Afail" ] = 0;
			}

			game[ "pml_Afail" ]++;
		}
	}

	if ( isdefined( game[ "pml_Dteam" ] ) && isdefined( game[ "pml_Dwon" ] ) )
	{
		if ( game[ "roundswon" ][ game[ "pml_Dteam" ] ] > game[ "pml_Dwon" ] )
		{
			game[ "pml_Dfail" ] = 0;
		}
		else
		{
			if ( !isdefined( game[ "pml_Dfail" ] ) )
			{
				game[ "pml_Dfail" ] = 0;
			}

			game[ "pml_Dfail" ]++;
		}
	}

	// baseline for the round that is about to start
	if ( isdefined( game[ "attackers" ] ) )
	{
		game[ "pml_Awon" ] = game[ "roundswon" ][ game[ "attackers" ] ];
		game[ "pml_Dwon" ] = game[ "roundswon" ][ game[ "defenders" ] ];
	}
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

/* Logs who picks the bomb up / drops it and how each round's bomb ends (used by the test analysis). */
pml_bomb_watch()
{
	level endon( "game_ended" );

	last = undefined;
	planted = false;

	for ( ;; )
	{
		wait 0.5;

		if ( !isdefined( level.sdbomb ) )
		{
			continue;
		}

		c = level.sdbomb.carrier;

		if ( isdefined( c ) && ( !isdefined( last ) || c != last ) )
		{
			logprint( "PMLBOMB;pickup;" + c.name + ";" + int( pml_timepassed() ) + "\n" );
			last = c;
		}
		else if ( !isdefined( c ) && isdefined( last ) )
		{
			logprint( "PMLBOMB;drop;" + int( level.sdbomb.curorigin[ 0 ] ) + ";" + int( level.sdbomb.curorigin[ 1 ] ) + ";" + int( pml_timepassed() ) + "\n" );
			last = undefined;
		}

		if ( level.bombplanted && !planted )
		{
			planted = true;
			logprint( "PMLBOMB;planted;" + int( pml_timepassed() ) + "\n" );
		}
	}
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

		if ( isdefined( self.pml_avoid ) && distance( wp, self.pml_avoid ) < 300 )
		{
			continue;
		}

		if ( pml_is_badgoal( wp ) )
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
		self.pml_inplace = false;
		level.pml_claim[ self getentitynumber() ] = pos;

		self.pml_hold = true;
		self SetScriptGoal( pos, 40 );
		self ClearScriptAimPos();
	}

	if ( !self.pml_arrived && distance2d( self.origin, self.pml_pos ) < 90 )
	{
		self.pml_arrived = true;
		self.pml_inplace = true;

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

/*
	Hold a fixed spot (a lane waypoint) instead of a ring around the site. Picks the nearest waypoint to
	'pos' that no teammate has claimed, so five bots on one lane spread along it.
*/
pml_hold_at( key, pos, aim, dwellmin, dwellmax )
{
	if ( !isdefined( self.pml_key ) || self.pml_key != key || !isdefined( self.pml_pos ) || gettime() > self.pml_until )
	{
		// same hold, dwell expired: shift to a different nearby spot (a player changes angle now and then)
		self.pml_alt = undefined;

		if ( isdefined( self.pml_key ) && self.pml_key == key && isdefined( self.pml_pos ) )
		{
			self.pml_alt = self.pml_pos;
		}

		pick = self pml_pick_near( pos, 260, 150 );

		self.pml_pos = pick;
		self.pml_key = key;
		self.pml_until = gettime() + int( 1000 * ( dwellmin + randomfloat( dwellmax - dwellmin ) ) );
		self.pml_arrived = false;
		self.pml_inplace = false;
		level.pml_claim[ self getentitynumber() ] = pick;

		self.pml_hold = true;
		self SetScriptGoal( pick, 40 );
		self ClearScriptAimPos();
	}

	if ( !self.pml_arrived && distance2d( self.origin, self.pml_pos ) < 90 )
	{
		self.pml_arrived = true;
		self.pml_inplace = true;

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

/* Nearest unclaimed waypoint to pos within radius (pos itself if it is free). */
pml_pick_near( pos, radius, minsep )
{
	num = self getentitynumber();
	prof = maps\mp\bots\_pml_maps::pml_profile();
	vertical = prof.vertical;
	bestwp = undefined;
	bestd = 99999999;

	for ( i = 0; i < level.waypoints.size; i++ )
	{
		wp = level.waypoints[ i ].origin;
		d = distance( wp, pos );

		if ( d > radius || d >= bestd )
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

			cd = distance( level.pml_claim[ c ], wp );

			if ( vertical && abs( level.pml_claim[ c ][ 2 ] - wp[ 2 ] ) > 70 )
			{
				// a teammate on another floor of the same building does not crowd me (Backlot / Crash
				// verticality: stack floors instead of everyone watching the same level)
				if ( cd < 70 )
				{
					clash = true;
					break;
				}

				continue;
			}

			if ( cd < minsep )
			{
				clash = true;
				break;
			}
		}

		if ( clash )
		{
			continue;
		}

		if ( isdefined( self.pml_avoid ) && distance( wp, self.pml_avoid ) < 300 )
		{
			continue;
		}

		if ( isdefined( self.pml_alt ) && distance( wp, self.pml_alt ) < 110 )
		{
			continue;
		}

		if ( pml_is_badgoal( wp ) )
		{
			continue;
		}

		bestd = d;
		bestwp = wp;
	}

	if ( !isdefined( bestwp ) )
	{
		return pos;
	}

	return bestwp;
}

/* Hold at path fraction 'frac' of lane 'lane' (side 0 attackers' route, 1 defenders'). False if no lane data. */
pml_hold_lane( key, side, siteidx, lane, frac, aim, dwellmin, dwellmax )
{
	pos = maps\mp\bots\_pml_maps::pml_lane_pos( side, siteidx, lane, frac );

	if ( !isdefined( pos ) )
	{
		return false;
	}

	self pml_hold_at( key + "L" + lane + "f" + int( frac * 100 ), pos, aim, dwellmin, dwellmax );
	return true;
}

pml_site_index( site )
{
	for ( i = 0; i < level.bombzones.size; i++ )
	{
		if ( level.bombzones[ i ] == site )
		{
			return i;
		}
	}

	return 0;
}

/* Has my team seen an enemy anywhere within the last 'age' seconds? (shared call-out, not omniscience) */
pml_intel_any( age )
{
	if ( !isdefined( level.pml_intel ) || !isdefined( level.pml_intel[ self.team ] ) )
	{
		return false;
	}

	return ( gettime() - level.pml_intel[ self.team ].time <= age * 1000 );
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

	// a bomb that this bot already failed to reach is left to someone else for a while
	if ( isdefined( self.pml_nofetch ) && gettime() < self.pml_nofetch )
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

		// a bot that gave up on this bomb does not block the next one
		if ( isdefined( p.pml_nofetch ) && gettime() < p.pml_nofetch )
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

	// set the goal ONCE per bomb position. Re-issuing it every tick restarts the walk each time, which both
	// jitters the bot and prevents Bot Warfare's stuck recovery (needs 3 s of uninterrupted walking) from firing.
	target = b.curorigin + ( 0, 0, 5 );

	if ( !isdefined( self.pml_fetchpos ) || distance( self.pml_fetchpos, target ) > 24 )
	{
		self.pml_fetchpos = target;
		self.pml_fetch_t = gettime();
		self.pml_fetch_direct = false;
		self SetScriptGoal( pml_goal_point( target ), 10 );
	}
	else if ( gettime() - self.pml_fetch_t > 35000 )
	{
		self.pml_nofetch = gettime() + 30000;
		self.pml_fetchpos = undefined;
		self ClearScriptGoal();
		self BotBuiltinPrintConsole( "pml: " + self.name + " gives up fetching an unreachable bomb" );
		return false;
	}
	else if ( !self HasScriptGoal() )
	{
		// the path walk ended (bad_path / goal) but the bomb is still not picked up: walk straight onto it with a
		// small-radius script goal. Never run without a script goal: Bot Warfare then sends the bot to a random
		// waypoint, overriding any direct botSetMoveTo. (A previous version cleared the goal once the bomb was
		// within 200 units and the bot wandered off.)
		self.pml_fetch_direct = true;
		self SetScriptGoal( pml_goal_point( target ), 8 );
	}

	return true;
}

pml_carrier( plan, site, rem )
{
	dist = distance2d( self.origin, site.curorigin );
	// walking time along the real route (on Crash/Crossfire/Citystreets it is 40-80% longer than the straight line)
	gp = site.curorigin;

	if ( isdefined( site.pml_goalpt ) )
	{
		gp = site.pml_goalpt;
	}

	eta = self pml_path_dist( gp ) / 185 + 1.5;
	enemies = self pml_enemies_alive();
	commit = self pml_eff_deadline( plan ) + 5 + eta + 1;

	if ( enemies == 0 )
	{
		commit = 9999;
	}

	// once committed the carrier finishes the plant: the estimate shrinks as the bot closes in, and re-checking it
	// every tick sent carriers walking back and forth between the staging spot and the site
	if ( rem > commit && !isdefined( self.pml_commit_t ) )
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

/*
	Lane for this bot under the plan's play. Lane 0 is the shortest route to the site, lane 1/2 are routes
	that really use other streets (see _pml_maps.gsc). With one usable lane everyone shares it and the
	claim spacing spreads them along it.
*/
pml_lane_of( plan, siteidx )
{
	nl = maps\mp\bots\_pml_maps::pml_lane_count( siteidx );
	role = self.pml_role;
	lane = 0;

	if ( role == "E2" )
	{
		lane = 1;
	}
	else if ( role == "R2" )
	{
		lane = 1;

		if ( plan.play == "smoke" )
		{
			lane = 0;
		}
	}

	if ( plan.play == "split" )
	{
		if ( role == "E1" || role == "R1" )
		{
			lane = 0;
		}
		else
		{
			lane = 1;
		}
	}

	// lurker: one non-carrier on the least obvious lane, observing until the execute
	if ( plan.lurk && self pml_is_lurker( plan ) )
	{
		lane = 2;
	}

	if ( lane >= nl )
	{
		lane = nl - 1;
	}

	return lane;
}

pml_is_lurker( plan )
{
	if ( !plan.lurk || self pml_is_carrier() )
	{
		return false;
	}

	return ( self.pml_role == "R2" );
}

pml_stage( plan, site )
{
	tp = self pml_timepassed();
	center = site.curorigin;
	role = self.pml_role;
	sidx = pml_site_index( site );

	// ---- lane staging (measured routes), falls back to the old distance rings if the lane data is missing
	if ( maps\mp\bots\_pml_maps::pml_lanes_ready() && isdefined( maps\mp\bots\_pml_maps::pml_lane_get( 0, sidx, 0 ) ) )
	{
		lane = self pml_lane_of( plan, sidx );

		ff = 0.55;
		fs = 0.74;

		if ( role == "E2" )
		{
			ff = 0.50;
			fs = 0.70;
		}
		else if ( role == "R1" )
		{
			ff = 0.45;
			fs = 0.62;
		}
		else if ( role == "R2" )
		{
			ff = 0.38;
			fs = 0.56;
		}

		if ( self pml_is_carrier() )
		{
			ff -= 0.08;
			fs -= 0.08;
		}

		// personalities (playbook 16.7): a bot is consistently a little more or less forward than its mates
		if ( !isdefined( self.pml_bias ) )
		{
			self.pml_bias = randomfloat( 0.11 ) - 0.05;
		}

		ff += self.pml_bias;
		fs += self.pml_bias;

		fwdtime = 12;

		if ( plan.play == "fast" )
		{
			ff += 0.10;
			fs += 0.10;
			fwdtime = 7;
		}
		else if ( plan.play == "delay" )
		{
			// let the common opening stop-nades expire before taking the ground (BL-A4 / DI-A4)
			fwdtime = 24;
		}
		else if ( plan.play == "smoke" && !plan.smokethrown && role == "E1" )
		{
			// CF-A2: E1 waits for R1's smoke on the crossing (never longer than 16 s)
			fwdtime = 16;
		}

		if ( self pml_is_lurker( plan ) )
		{
			// the lurker keeps its forward lane watch until the execute begins
			self.pml_anchor = undefined;
			self pml_hold_lane( "lurk", 0, sidx, lane, 0.5, maps\mp\bots\_pml_maps::pml_lane_contact_pos( sidx, lane ), 10, 16 );
			return;
		}

		self.pml_anchor = undefined;

		if ( tp < fwdtime )
		{
			self pml_hold_lane( "fwd", 0, sidx, lane, ff, undefined, 6, 10 );
		}
		else
		{
			cp = maps\mp\bots\_pml_maps::pml_lane_contact_pos( sidx, lane );
			aim = undefined;

			if ( isdefined( cp ) )
			{
				aim = cp + ( 0, 0, 40 );
			}

			self pml_hold_lane( "set", 0, sidx, lane, fs, aim, 12, 25 );
		}

		return;
	}

	// ---- fallback: radii by role around the site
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

/*
	Split play (BL-A3, CR-A3, DI-A2, ST-A3, VA-A2): both groups must be in place before either executes,
	so the defenders cannot take one fight at a time. The round clock overrides the wait.
*/
pml_split_ready( plan )
{
	for ( i = 0; i < level.players.size; i++ )
	{
		p = level.players[ i ];

		if ( !isdefined( p ) || !isalive( p ) || p.team != self.team || !isdefined( p.pers[ "isBot" ] ) || !isdefined( p.pml_role ) )
		{
			continue;
		}

		if ( p.pml_role == "S" )
		{
			continue;
		}

		if ( !isdefined( p.pml_inplace ) || !p.pml_inplace )
		{
			return false;
		}
	}

	return true;
}

pml_support( plan, site, rem )
{
	center = site.curorigin;
	dl = self pml_eff_deadline( plan );
	sidx = pml_site_index( site );
	prof = maps\mp\bots\_pml_maps::pml_profile();
	tp = self pml_timepassed();

	// DI-A3 adaptive: head for the middle first, then pick the site the defenders were NOT seen at
	if ( plan.play == "adaptive" && !plan.adapted && tp > 20 && level.bombzones.size > 1 )
	{
		plan.adapted = true;
		seen = self pml_intel_site( 25 );

		if ( seen >= 0 && seen == plan.siteidx )
		{
			plan.siteidx = ( seen + 1 ) % level.bombzones.size;
			self BotBuiltinPrintConsole( "pml: adaptive switch to site " + plan.siteidx + " (enemy seen at " + seen + ")" );
			return;
		}
	}

	// CF-A2 smoke the crossing: R1 smokes the contested point of lane 0 once it is in place
	if ( plan.play == "smoke" && !plan.smokethrown && self.pml_role == "R1" && tp > 8 && self.pml_inplace )
	{
		plan.smokethrown = true;
		cp = maps\mp\bots\_pml_maps::pml_lane_contact_pos( sidx, 0 );

		if ( isdefined( cp ) )
		{
			self pml_nade( cp + ( 0, 0, 30 ), "smoke" );
		}
	}

	// snipers take a long angle on the site for the whole round (shorter lines on the close-quarters maps)
	if ( self.pml_role == "S" && rem > dl + 6 )
	{
		smin = 800;
		smax = 1500;

		if ( !prof.longscope )
		{
			smin = 450;
			smax = 1000;
		}

		self pml_sniper_hold( "snipe", center, smin, smax, 20, 40 );
		return;
	}

	execat = dl + 22;

	if ( plan.play == "delay" )
	{
		execat = dl + 14;
	}
	else if ( plan.play == "fast" )
	{
		execat = dl + 34;
	}

	if ( self pml_enemies_alive() == 0 )
	{
		execat = 9999;
	}

	// fake: E2 and R1 show pressure (smoke) at the other site, then rotate to the real one
	if ( plan.style == "fake" && ( self.pml_role == "E2" || self.pml_role == "R1" ) && rem > dl + 40 )
	{
		fsite = level.bombzones[ plan.fakeidx ];
		fidx = plan.fakeidx;

		self.pml_anchor = undefined;

		if ( !self pml_hold_lane( "fake", 0, fidx, 0, 0.80, fsite.curorigin + ( 0, 0, 40 ), 8, 12 ) )
		{
			self pml_hold( "fake", fsite.curorigin, 500, 900, true, fsite.curorigin + ( 0, 0, 40 ), 8, 12 );
		}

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

	// split: wait (inside the clock) until both groups are in place
	if ( plan.play == "split" && !plan.split_go && rem > dl + 10 )
	{
		if ( !self pml_split_ready( plan ) )
		{
			self pml_stage( plan, site );
			return;
		}

		// latched: executing bots re-pick positions (clearing their in-place flag), which must not
		// send the others back to staging
		plan.split_go = true;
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

	// each group enters from its own lane's end (split/default), buddies share a lane so they can trade
	lane = self pml_lane_of( plan, sidx );
	lp = maps\mp\bots\_pml_maps::pml_lane_pos( 0, sidx, lane, 0.9 );

	if ( isdefined( lp ) )
	{
		self.pml_anchor = lp;
	}
	else
	{
		self.pml_anchor = self pml_buddy_origin();
	}

	self pml_hold( "exec", center, 120, 450, true, center + ( 0, 0, 40 ), 10, 15 );

	if ( self pml_timeleft() < dl + 8 && randomint( 100 ) < 8 )
	{
		self pml_nade( center, "frag" );
	}
}

/*
	Scope hold with relocation (playbook 2.5): after a revealing exchange (the bot had an enemy in sight or
	was flashed) it moves to a different line instead of re-peeking the same one.
*/
pml_sniper_hold( key, center, rmin, rmax, dmin, dmax )
{
	if ( isdefined( self.bot.target ) )
	{
		if ( !isdefined( self.pml_revealed ) )
		{
			self.pml_revealed = gettime();
		}
	}
	else if ( isdefined( self.pml_revealed ) && gettime() - self.pml_revealed > 3500 )
	{
		self.pml_revealed = undefined;

		if ( !isdefined( self.pml_lastreloc ) || gettime() - self.pml_lastreloc > 14000 )
		{
			self.pml_lastreloc = gettime();
			self.pml_avoid = self.origin;
			self.pml_key = undefined;
			self BotBuiltinPrintConsole( "pml: " + self.name + " scope relocates after contact" );
		}
	}

	self pml_hold( key, center, rmin, rmax, true, center + ( 0, 0, 40 ), dmin, dmax );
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
		self BotBuiltinPrintConsole( "pml: " + self.name + " commit rem=" + int( rem ) + " dist=" + int( distance2d( self.origin, site.curorigin ) ) + " deadline=" + plan.deadline + " eff=" + self pml_eff_deadline( plan ) + " goalwp=" + self.pml_pd_end );
	}

	if ( !self pml_reach_site( site, true ) )
	{
		self.bot_lock_goal = false;
		wait 0.5;
		return;
	}

	rem = self pml_timeleft();

	if ( level.bombplanted || self inLastStand() || site isInUse() )
	{
		self.bot_lock_goal = false;
		wait 0.5;
		return;
	}

	// a human would not start planting into a fight unless the clock forces it
	if ( self HasThreat() && rem > 14 )
	{
		self.bot_lock_goal = false;
		wait 0.5;
		return;
	}

	self BotBuiltinPrintConsole( "pml: " + self.name + " PLANT start, round clock remaining " + int( rem ) + "s, travel " + int( ( gettime() - self.pml_commit_t ) / 1000 ) + "s" );

	self pml_use_stance();
	self pml_press_use( site, true );

	self ClearScriptGoal();
	self.bot_lock_goal = false;

	if ( level.bombplanted )
	{
		self BotBuiltinPrintConsole( "pml: " + self.name + " PLANT done" );
	}
	else
	{
		self BotBuiltinPrintConsole( "pml: " + self.name + " PLANT failed touch=" + self istouching( site.trigger ) + " alive=" + isalive( self ) + " d2=" + int( distance2d( self.origin, site.curorigin ) ) + " weapon=" + self getcurrentweapon() + " stance=" + self getstance() );
	}
}

/*
	Walks to the bombsite trigger and returns true once the bot is inside it. The path goal is only the first try:
	the centre of a site is often blocked by the bomb model or a crate, so when the path walk ends short (bad path)
	the bot walks the last stretch straight in instead of retrying the same walk forever.
*/
/*
	Bot Warfare's A* ends its path at the waypoint nearest to the goal, and falls back to "nearest waypoint with sight"
	(searching the WHOLE map) when that waypoint cannot see the goal point. A bombsite centre often fails that sight check by a few
	units, so a carrier was sent to a waypoint ~1800 units away (Crash site A), walked there, turned around and repeated.
	This returns a point at or near pos whose nearest waypoint is on the same level and can see it, so the path ends where we expect.
*/
pml_goal_point( pos )
{
	best = -1;
	bd = 99999999;

	for ( i = 0; i < level.waypoints.size; i++ )
	{
		o = level.waypoints[ i ].origin;

		if ( abs( o[ 2 ] - pos[ 2 ] ) > 90 )
		{
			continue;
		}

		d = distance( o, pos );

		if ( d < bd )
		{
			bd = d;
			best = i;
		}
	}

	if ( best < 0 )
	{
		best = maps\mp\bots\_bot_utility::getNearestWaypoint( pos );
	}

	if ( !isdefined( best ) || best < 0 )
	{
		return pos;
	}

	wo = level.waypoints[ best ].origin;

	for ( f = 0; f <= 1.001; f += 0.1 )
	{
		pt = pos + ( wo - pos ) * f;

		if ( maps\mp\bots\_bot_utility::getNearestWaypoint( pt ) == best && bullettracepassed( pt + ( 0, 0, 15 ), wo + ( 0, 0, 15 ), false, undefined ) )
		{
			return pt;
		}
	}

	return wo;
}

/*
	Walks to the bombsite trigger and returns true once the bot is inside it. The goal is a point whose path really ends at the
	site (see pml_goal_point); if the walk ends short (bad path) the bot returns false and the caller tries again.
*/
pml_reach_site( site, planting )
{
	if ( !isdefined( site.pml_goalpt ) )
	{
		site.pml_goalpt = pml_goal_point( site.curorigin + ( 0, 0, 5 ) );
		self BotBuiltinPrintConsole( "pml: site goal point " + int( site.pml_goalpt[ 0 ] ) + "," + int( site.pml_goalpt[ 1 ] ) + "," + int( site.pml_goalpt[ 2 ] ) + " for site at " + int( site.curorigin[ 0 ] ) + "," + int( site.curorigin[ 1 ] ) + "," + int( site.curorigin[ 2 ] ) );
	}

	goalpt = site.pml_goalpt;

	if ( !self istouching( site.trigger ) )
	{
		self SetScriptGoal( goalpt, 10 );

		if ( planting )
		{
			self thread maps\mp\bots\_bot_script::bot_go_plant( site );
		}
		else
		{
			self thread maps\mp\bots\_bot_script::bot_go_defuse( site );
		}

		event = self waittill_any_return( "goal", "bad_path", "new_goal" );

		if ( event == "new_goal" )
		{
			return false;
		}

		// Keep the goal once the bot is inside the trigger: with no script goal Bot Warfare sends the bot wandering to a
		// random waypoint, and the plant/defuse hold timer then runs out while it walks back (a plant that "failed" after
		// the bot walked 100+ units away on Crossfire). pml_press_use replaces the goal with the bot's own position.
		if ( !self istouching( site.trigger ) )
		{
			self ClearScriptGoal();
		}
	}

	if ( level.bombplanted == planting )
	{
		if ( !self istouching( site.trigger ) )
		{
			self ClearScriptGoal();
		}

		return self istouching( site.trigger );
	}

	// still outside the trigger after reaching the goal point: shuffle onto it with a small-radius script goal
	// (a bot with NO script goal wanders to a random waypoint and would override any direct botSetMoveTo)
	if ( !self istouching( site.trigger ) && distance2d( self.origin, site.curorigin ) < 250 )
	{
		self SetScriptGoal( goalpt, 8 );

		t0 = gettime();

		while ( !self istouching( site.trigger ) && gettime() - t0 < 3000 && isalive( self ) && level.bombplanted != planting )
		{
			wait 0.1;

			if ( !self HasScriptGoal() )
			{
				self SetScriptGoal( goalpt, 8 );
			}
		}

		if ( !self istouching( site.trigger ) )
		{
			self ClearScriptGoal();
		}
	}

	return self istouching( site.trigger );
}

/*
	Holds the use button for the whole plant/defuse. Bot Warfare's own use-button taps (gun pickup watcher, killcam)
	must not cancel the hold (a single released frame resets the progress), so they are blocked while this runs, and
	the press is renewed if the game does not register the bot as using the object.
*/
pml_press_use( site, planting )
{
	total = ( site.usetime / 1000 ) + 1.0;
	self.pml_usebusy_until = gettime() + int( ( total + 2 ) * 1000 );

	// Freeze Bot Warfare's walking for the whole hold. A script goal at the bot's own position does not work: the bot is still moving
	// when the goal is taken, overshoots it, and the walk code then paths back around a wall (the carrier walked 100+ units off the
	// site and the hold timer ran out). stop_move makes walk() just stand still; kill_goal ends any walk already running.
	self.bot.stop_move = true;
	self notify( "kill_goal" );
	self ClearScriptGoal();
	self maps\mp\bots\_bot_internal::botSetMoveTo( self.origin );
	self SetScriptAimPos( self pml_use_aimpos( site ) );

	// wait for the bot to stand still, but never forever (a bot pushed around by a teammate would otherwise freeze here)
	w0 = gettime();

	while ( ( !self isonground() || lengthsquared( self getvelocity() ) > 1 ) && gettime() - w0 < 1500 && isalive( self ) )
	{
		wait 0.05;
	}

	// not inside the trigger after stopping: do not burn the hold time out here, let the caller walk back in
	if ( isalive( self ) && !self istouching( site.trigger ) )
	{
		self.bot.stop_move = false;
		self ClearScriptAimPos();
		self.pml_usebusy_until = undefined;
		return;
	}

	t = 0;
	lastpress = -9;
	self notify( "bot_use" );

	while ( t < total && isalive( self ) && level.bombplanted != planting )
	{
		if ( t - lastpress >= 0.8 && ( t < 0.2 || !site isInUse() ) )
		{
			// the game starts a plant/defuse on a fresh press of the use button: when the first press was missed, release for a
			// moment before pressing again (re-pressing while the button is still held gives it no new press to react to)
			if ( t >= 0.2 )
			{
				self notify( "bot_use" );
				self BotBuiltinBotAction( "-activate" );
				wait 0.1;
				t += 0.1;
			}

			lastpress = t;
			self thread BotPressUse( total - t + 0.5 );
		}

		wait 0.1;
		t += 0.1;
	}

	self notify( "bot_use" );
	self BotBuiltinBotAction( "-activate" );
	self.bot.stop_move = false;
	self ClearScriptAimPos();
	self maps\mp\bots\_bot_internal::stand();
	self.pml_usebusy_until = undefined;
}

/*
	A stable place to look while holding use on the bomb: out in the direction of the bomb and a little below eye level, never the
	bot's own position. Bot Warfare otherwise looks at its last walk goal, which is a point at (or stale height above) the bot
	itself once it stands on the site, so the view pointed at the sky and the yaw flipped from frame to frame.
*/
pml_use_aimpos( site )
{
	eye = self geteye();
	d = ( site.curorigin[ 0 ] - self.origin[ 0 ], site.curorigin[ 1 ] - self.origin[ 1 ], 0 );

	if ( length( d ) < 12 )
	{
		ang = self getplayerangles();
		d = anglestoforward( ( 0, ang[ 1 ], 0 ) );
		d = ( d[ 0 ], d[ 1 ], 0 );
	}

	d = vectornormalize( d );

	return ( eye[ 0 ] + d[ 0 ] * 160, eye[ 1 ] + d[ 1 ] * 160, eye[ 2 ] - 40 );
}

/* Stance for planting/defusing: standing or crouched like a player (a bot lying prone on the site and flipping stance mid-hold looked broken). */
pml_use_stance()
{
	if ( randomint( 100 ) < 35 )
	{
		self maps\mp\bots\_bot_internal::crouch();
	}
	else
	{
		self maps\mp\bots\_bot_internal::stand();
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
	sniper = ( self.pml_role == "S" );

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
	sidx = pml_site_index( site );
	prof = maps\mp\bots\_pml_maps::pml_profile();
	tp = self pml_timepassed();
	role = self.pml_role;

	if ( sniper )
	{
		smin = 800;
		smax = 1500;

		if ( !prof.longscope )
		{
			smin = 450;
			smax = 1000;
		}

		if ( plan.dplay == "passive" )
		{
			// a safer line, further back (BL-D3 / ST-D3: give up the riskiest early wide peek)
			smin += 150;
		}

		self pml_sniper_hold( key + "s", site.curorigin, smin, smax, 20, 40 );
		return;
	}

	if ( roamer )
	{
		self pml_hold( key + "r", site.curorigin, 450, 900, true, site.curorigin + ( 0, 0, 40 ), 10, 20 );
		return;
	}

	// ---- entry roles hold the forward end of the defenders' own lane to this site
	if ( ( role == "E1" || role == "E2" ) && maps\mp\bots\_pml_maps::pml_lanes_ready() && isdefined( maps\mp\bots\_pml_maps::pml_lane_get( 1, sidx, 0 ) ) )
	{
		lane = 0;

		if ( role == "E2" && isdefined( game[ "pml_lndiv" ][ 100 + sidx * 10 + 1 ] ) && game[ "pml_lndiv" ][ 100 + sidx * 10 + 1 ] >= 25 )
		{
			lane = 1;
		}

		frac = 0.62;

		if ( plan.dplay == "antirush" )
		{
			// DEF stop-nade plays: wait off the grenade danger zone early, then step up
			if ( tp < 14 )
			{
				frac = 0.80;
			}

			if ( !self.pml_stoped && tp > 3 && tp < 10 )
			{
				self.pml_stoped = true;
				self pml_stop_nade_geom( sidx );
			}
		}
		else if ( plan.dplay == "passive" )
		{
			frac = 0.88;
		}
		else if ( plan.dplay == "denial" )
		{
			frac = 0.58;
		}

		cp = maps\mp\bots\_pml_maps::pml_lane_contact_pos( sidx, 0 );
		aim = undefined;

		if ( isdefined( cp ) )
		{
			aim = cp + ( 0, 0, 40 );
		}

		// DI-D3 information push: one entry player takes the contact point for a few seconds when nothing
		// has been seen, and falls back on any contact or when a teammate dies
		if ( plan.dplay == "push" && role == "E1" && !isdefined( self.pml_pushdone ) )
		{
			if ( !isdefined( self.pml_push_t ) && tp > 25 && tp < 70 && !self pml_intel_any( 20 ) && pml_alive_count( self.team ) >= 4 )
			{
				self.pml_push_t = gettime();
				self.pml_push_n = pml_alive_count( self.team );
				self BotBuiltinPrintConsole( "pml: " + self.name + " information push" );
			}

			if ( isdefined( self.pml_push_t ) )
			{
				if ( gettime() - self.pml_push_t > 10000 || self pml_intel_any( 8 ) || pml_alive_count( self.team ) < self.pml_push_n || !isdefined( cp ) )
				{
					self.pml_pushdone = true;
					self.pml_key = undefined;
				}
				else
				{
					self pml_hold_at( "push", cp, aim, 8, 10 );
					return;
				}
			}
		}

		self pml_hold_lane( "df", 1, sidx, lane, frac, aim, 18, 35 );
		return;
	}

	// ---- support rifles / anchors hold rings around the site
	if ( plan.dplay == "denial" && role == "R1" && maps\mp\bots\_pml_maps::pml_lanes_ready() )
	{
		if ( self pml_hold_lane( "dd", 1, sidx, 0, 0.5, site.curorigin + ( 0, 0, 40 ), 18, 35 ) )
		{
			return;
		}
	}

	self pml_hold( key, site.curorigin, 200, 650, true, site.curorigin + ( 0, 0, 40 ), 18, 35 );
}

/*
	Opening stop frag from geometry, not a typed lineup: among the attackers' lane-0 waypoints pick the one
	the attackers should reach about when the grenade lands, within frag range of me. Landing accuracy is
	unverified in-engine (docs/TEST_RESULTS.md); pml_nade refuses unsafe or out-of-range throws.
*/
pml_stop_nade_geom( sidx )
{
	p = maps\mp\bots\_pml_maps::pml_lane_get( 0, sidx, 0 );

	if ( !isdefined( p ) )
	{
		return;
	}

	want = ( self pml_timepassed() + 3.0 ) * 190;
	cum = 0;
	best = undefined;
	bestd = 99999;

	for ( i = 1; i < p.size; i++ )
	{
		cum += distance( level.waypoints[ p[ i - 1 ] ].origin, level.waypoints[ p[ i ] ].origin );
		o = level.waypoints[ p[ i ] ].origin;
		d = distance( self.origin, o );

		if ( d < 450 || d > 950 )
		{
			continue;
		}

		err = abs( cum - want );

		if ( err < bestd )
		{
			bestd = err;
			best = o;
		}
	}

	if ( isdefined( best ) && bestd < 500 )
	{
		self pml_nade( best, "frag" );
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

	if ( !self pml_reach_site( site, false ) )
	{
		self.bot_lock_goal = false;
		wait 0.5;
		return;
	}

	bt = pml_bombleft();

	if ( !level.bombplanted || self inLastStand() )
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

	self pml_use_stance();
	self pml_press_use( site, false );

	self ClearScriptGoal();
	self.bot_lock_goal = false;

	if ( !level.bombplanted && level.bombDefused )
	{
		self BotBuiltinPrintConsole( "pml: " + self.name + " DEFUSE done" );
	}
	else if ( level.bombplanted )
	{
		self BotBuiltinPrintConsole( "pml: " + self.name + " DEFUSE failed touch=" + self istouching( site.trigger ) + " alive=" + isalive( self ) + " d2=" + int( distance2d( self.origin, site.curorigin ) ) + " weapon=" + self getcurrentweapon() + " stance=" + self getstance() );
	}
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

