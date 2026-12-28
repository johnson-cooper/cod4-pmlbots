/*
	pmlbots - map knowledge layer (lanes) and per-map play profiles.

	NOTHING here is a hand-typed coordinate. Lanes are measured in the engine at map load from
	  - the stock S&D spawn entities (mp_sd_spawn_attacker / mp_sd_spawn_defender),
	  - the bombzone trigger origins, and
	  - the Bot Warfare waypoint graph for the map (scriptdata/waypoints/<map>_wp.csv).
	For each bombsite we compute the shortest route from the attacker spawn (lane 0) and up to two
	routes that are forced to use different streets (lane 1/2, found by penalising the edges already
	used). The same is done from the defender spawn. A lane is a list of waypoint indexes, so every
	position a play uses is a real graph node (reachable by construction).

	The per-map profiles below only choose WHICH generic play types the playbook describes for that map
	and how often (weights); the play ids (BL-A1, CR-D3, ...) are the playbook's names. The playbook's
	named landmarks (construction, blue, B rooms, market, statue...) are NOT bound to coordinates: the
	playbook itself says those must be verified in-game against the original map, and this project has no
	such verified data. See docs/MAP_PLAYS.md.

	Lanes are stored in game[] (survives map_restart between rounds); only arrays/ints/vectors are used.
*/

#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\bots\_bot_utility;

/* ---------------------------------------------------------------------------------------------
	Lane building
--------------------------------------------------------------------------------------------- */

/*
	Starts the one-off lane build for this map (idempotent; safe to call every round).
*/
pml_lanes_start()
{
	mapname = getdvar( "mapname" );

	if ( isdefined( game[ "pml_lanes_done" ] ) && game[ "pml_lanes_done" ] == mapname )
	{
		return;
	}

	if ( isdefined( level.pml_lanes_busy ) && level.pml_lanes_busy )
	{
		return;
	}

	level.pml_lanes_busy = true;
	level thread pml_lanes_build( mapname );
}

pml_lanes_ready()
{
	return ( isdefined( game[ "pml_lanes_done" ] ) && game[ "pml_lanes_done" ] == getdvar( "mapname" ) && isdefined( game[ "pml_ln" ] ) );
}

pml_lanes_build( mapname )
{
	level endon( "game_ended" );

	// wait for waypoints (loaded by Bot Warfare) and the gametype's bombzones
	for ( i = 0; i < 400; i++ )
	{
		if ( isdefined( level.waypoints ) && level.waypoints.size > 10 && isdefined( level.bombzones ) && level.bombzones.size > 0 )
		{
			break;
		}

		wait 0.25;
	}

	if ( !isdefined( level.waypoints ) || level.waypoints.size < 10 || !isdefined( level.bombzones ) || level.bombzones.size < 1 )
	{
		level.pml_lanes_busy = false;
		return;
	}

	wait 1;

	// physically blocked waypoint links are dropped before any lane is computed
	if ( getdvar( "pml_repair_links" ) != "0" )
	{
		pml_validate_links();
	}

	asp = getentarray( "mp_sd_spawn_attacker", "classname" );
	dsp = getentarray( "mp_sd_spawn_defender", "classname" );

	if ( !asp.size || !dsp.size )
	{
		level.pml_lanes_busy = false;
		return;
	}

	awp = pml_spawn_wp( asp );
	dwp = pml_spawn_wp( dsp );

	nz = level.bombzones.size;
	swp = [];

	for ( s = 0; s < nz; s++ )
	{
		swp[ s ] = getNearestWaypoint( level.bombzones[ s ].curorigin );
	}

	ln = [];

	// base trees (lane 0 for every site comes from one search per side)
	dA = pml_dijkstra( awp, undefined );
	parA = level.pml_par;
	dD = pml_dijkstra( dwp, undefined );
	parD = level.pml_par;

	div = [];

	for ( s = 0; s < nz; s++ )
	{
		p0 = pml_path( parA, awp, swp[ s ] );
		ln[ 0 * 100 + s * 10 + 0 ] = p0;

		pen = [];
		pen = pml_penalise( pen, p0, 4.0 );
		d1 = pml_dijkstra( awp, pen );
		p1 = pml_path( level.pml_par, awp, swp[ s ] );
		v1 = pml_diversity( p1, p0, undefined );

		if ( v1 < 0.25 )
		{
			pen = [];
			pen = pml_penalise( pen, p0, 14.0 );
			d1 = pml_dijkstra( awp, pen );
			p1b = pml_path( level.pml_par, awp, swp[ s ] );
			v1b = pml_diversity( p1b, p0, undefined );

			if ( v1b > v1 )
			{
				p1 = p1b;
				v1 = v1b;
			}
		}

		ln[ 0 * 100 + s * 10 + 1 ] = p1;
		div[ 0 * 100 + s * 10 + 1 ] = int( v1 * 100 );

		pen = [];
		pen = pml_penalise( pen, p0, 6.0 );
		pen = pml_penalise( pen, p1, 6.0 );
		d2 = pml_dijkstra( awp, pen );
		p2 = pml_path( level.pml_par, awp, swp[ s ] );
		v2 = pml_diversity( p2, p0, p1 );
		ln[ 0 * 100 + s * 10 + 2 ] = p2;
		div[ 0 * 100 + s * 10 + 2 ] = int( v2 * 100 );

		// defender side
		q0 = pml_path( parD, dwp, swp[ s ] );
		ln[ 1 * 100 + s * 10 + 0 ] = q0;

		pen = [];
		pen = pml_penalise( pen, q0, 4.0 );
		dd1 = pml_dijkstra( dwp, pen );
		q1 = pml_path( level.pml_par, dwp, swp[ s ] );
		w1 = pml_diversity( q1, q0, undefined );
		ln[ 1 * 100 + s * 10 + 1 ] = q1;
		div[ 1 * 100 + s * 10 + 1 ] = int( w1 * 100 );
	}

	game[ "pml_ln" ] = ln;
	game[ "pml_lndiv" ] = div;
	game[ "pml_dA" ] = dA;
	game[ "pml_dD" ] = dD;
	game[ "pml_awp" ] = awp;
	game[ "pml_dwp" ] = dwp;
	game[ "pml_lanes_done" ] = mapname;
	level.pml_lanes_busy = false;

	// one summary line per map for the test logs / docs (counts and lengths only)
	for ( s = 0; s < nz; s++ )
	{
		msg = "pml: lanes " + mapname + " site" + s + " att[len/div%]";

		for ( k = 0; k < 3; k++ )
		{
			p = ln[ s * 10 + k ];

			if ( isdefined( p ) )
			{
				d = 0;

				if ( isdefined( div[ s * 10 + k ] ) )
				{
					d = div[ s * 10 + k ];
				}

				msg = msg + " L" + k + "=" + int( pml_plen( p ) ) + "/" + d;
			}
		}

		msg = msg + " def[len] D0=" + int( pml_plen( ln[ 100 + s * 10 ] ) ) + " contact0=" + int( game[ "pml_dA" ][ swp[ s ] ] );
		BotBuiltinPrintConsole( msg );
		logprint( "PMLL;" + msg + "\n" );
	}
}

/*
	In-engine waypoint validation. For every link between two waypoints at about the same height, sweep the
	standing player hull (starting 20 units above the floor, just over the 18-unit step height) from one to
	the other and back. A link that is blocked in both directions is a prop, wall or clip brush in the way
	(bots stand in front of it and jump on the spot). The link is cut for the whole match unless that would
	disconnect its two ends. Every cut is logged (PMLV;map;a;b;gap) so the list can be reviewed.
*/
pml_validate_links()
{
	n = level.waypoints.size;

	if ( !isdefined( game[ "pml_bad" ] ) )
	{
		game[ "pml_bad" ] = [];
	}

	checked = 0;
	cut = 0;

	for ( a = 0; a < n; a++ )
	{
		oa = level.waypoints[ a ].origin;
		ch = level.waypoints[ a ].children;

		for ( k = 0; k < ch.size; k++ )
		{
			b = ch[ k ];

			if ( b < a )
			{
				continue;
			}

			ob = level.waypoints[ b ].origin;

			if ( abs( ob[ 2 ] - oa[ 2 ] ) > 24 )
			{
				continue;
			}

			checked++;

			s1 = oa + ( 0, 0, 20 );
			e1 = ob + ( 0, 0, 20 );
			r1 = playerphysicstrace( s1, e1, false, undefined );
			g1 = distance( r1, e1 );

			// a real obstacle stops the hull well short of the target; a waypoint that merely hugs a wall stops
			// a few units short, which is not a blocked link
			need = distance( oa, ob ) * 0.25;

			if ( need < 40 )
			{
				need = 40;
			}

			if ( g1 > need )
			{
				r2 = playerphysicstrace( e1, s1, false, undefined );
				g2 = distance( r2, s1 );

				if ( g2 > need && game[ "pml_bad" ].size < 90 )
				{
					maps\mp\bots\_pml_sd::pml_cut_link( a, b );

					if ( maps\mp\bots\_pml_sd::pml_reachable( a, b ) )
					{
						game[ "pml_bad" ][ game[ "pml_bad" ].size ] = a * 1000 + b;
						cut++;
						logprint( "PMLV;" + getdvar( "mapname" ) + ";" + a + ";" + b + ";" + int( distance( oa, ob ) ) + ";" + int( g1 ) + ";" + int( oa[ 0 ] ) + ";" + int( oa[ 1 ] ) + ";" + int( oa[ 2 ] ) + "\n" );
					}
					else
					{
						level.waypoints[ a ].children[ level.waypoints[ a ].children.size ] = b;
						level.waypoints[ b ].children[ level.waypoints[ b ].children.size ] = a;
					}

					// the list we are iterating may have changed
					ch = level.waypoints[ a ].children;
					k = -1;

					if ( cut > 90 )
					{
						return;
					}
				}
			}

			if ( checked % 40 == 0 )
			{
				wait 0.05;
			}
		}
	}

	msg = "pml: link validation " + getdvar( "mapname" ) + " checked=" + checked + " cut=" + cut;
	BotBuiltinPrintConsole( msg );
	logprint( "PMLV;" + msg + "\n" );
}

/* Nearest waypoint (with sight if possible) to the centroid of a set of spawn entities. */
pml_spawn_wp( ents )
{
	c = ( 0, 0, 0 );

	for ( i = 0; i < ents.size; i++ )
	{
		c = c + ents[ i ].origin;
	}

	c = c / ents.size;

	best = undefined;
	bd = 99999999;

	for ( i = 0; i < ents.size; i++ )
	{
		d = distancesquared( ents[ i ].origin, c );

		if ( d < bd )
		{
			bd = d;
			best = ents[ i ].origin;
		}
	}

	wp = getNearestWaypoint( best );

	if ( !bullettracepassed( best + ( 0, 0, 30 ), level.waypoints[ wp ].origin + ( 0, 0, 30 ), false, undefined ) )
	{
		w2 = GetNearestWaypointWithSight( best );

		if ( isdefined( w2 ) )
		{
			wp = w2;
		}
	}

	return wp;
}

/*
	Single-source shortest path over the waypoint graph. 'pen' maps a*1000+b -> weight multiplier.
	Returns the distance array; parents are left in level.pml_par. Yields every few expansions.
*/
pml_dijkstra( src, pen )
{
	n = level.waypoints.size;
	dist = [];
	par = [];
	done = [];

	for ( i = 0; i < n; i++ )
	{
		dist[ i ] = 9999999;
		par[ i ] = -1;
		done[ i ] = false;
	}

	dist[ src ] = 0;
	steps = 0;

	for ( k = 0; k < n; k++ )
	{
		best = -1;
		bd = 9999998;

		for ( i = 0; i < n; i++ )
		{
			if ( !done[ i ] && dist[ i ] < bd )
			{
				bd = dist[ i ];
				best = i;
			}
		}

		if ( best < 0 )
		{
			break;
		}

		done[ best ] = true;
		o = level.waypoints[ best ].origin;
		ch = level.waypoints[ best ].children;

		for ( c = 0; c < ch.size; c++ )
		{
			j = ch[ c ];
			w = distance( o, level.waypoints[ j ].origin );

			if ( isdefined( pen ) && isdefined( pen[ best * 1000 + j ] ) )
			{
				w = w * pen[ best * 1000 + j ];
			}

			nd = dist[ best ] + w;

			if ( nd < dist[ j ] )
			{
				dist[ j ] = nd;
				par[ j ] = best;
			}
		}

		steps++;

		if ( steps % 14 == 0 )
		{
			wait 0.05;
		}
	}

	level.pml_par = par;
	return dist;
}

pml_path( par, src, dst )
{
	rev = [];
	cur = dst;
	guard = 0;

	while ( cur != -1 && guard < 500 )
	{
		rev[ rev.size ] = cur;

		if ( cur == src )
		{
			break;
		}

		cur = par[ cur ];
		guard++;
	}

	path = [];

	if ( rev.size == 0 || rev[ rev.size - 1 ] != src )
	{
		return path;
	}

	for ( i = rev.size - 1; i >= 0; i-- )
	{
		path[ path.size ] = rev[ i ];
	}

	return path;
}

pml_penalise( pen, path, f )
{
	for ( i = 0; i + 1 < path.size; i++ )
	{
		a = path[ i ];
		b = path[ i + 1 ];
		pen[ a * 1000 + b ] = f;
		pen[ b * 1000 + a ] = f;
	}

	return pen;
}

/* Fraction of 'path' nodes farther than 220 units from every node of ref1 (and ref2). */
pml_diversity( path, ref1, ref2 )
{
	if ( !path.size )
	{
		return 0;
	}

	far = 0;

	for ( i = 0; i < path.size; i++ )
	{
		o = level.waypoints[ path[ i ] ].origin;
		near = false;

		for ( j = 0; j < ref1.size && !near; j++ )
		{
			if ( distance( o, level.waypoints[ ref1[ j ] ].origin ) < 220 )
			{
				near = true;
			}
		}

		if ( isdefined( ref2 ) )
		{
			for ( j = 0; j < ref2.size && !near; j++ )
			{
				if ( distance( o, level.waypoints[ ref2[ j ] ].origin ) < 220 )
				{
					near = true;
				}
			}
		}

		if ( !near )
		{
			far++;
		}
	}

	return far / path.size;
}

pml_plen( path )
{
	if ( !isdefined( path ) )
	{
		return 0;
	}

	t = 0;

	for ( i = 1; i < path.size; i++ )
	{
		t += distance( level.waypoints[ path[ i - 1 ] ].origin, level.waypoints[ path[ i ] ].origin );
	}

	return t;
}

/* ---------------------------------------------------------------------------------------------
	Lane queries (used by _pml_sd.gsc). side: 0 = attackers' route from their spawn, 1 = defenders'.
--------------------------------------------------------------------------------------------- */

pml_lane_get( side, site, lane )
{
	if ( !pml_lanes_ready() )
	{
		return undefined;
	}

	p = game[ "pml_ln" ][ side * 100 + site * 10 + lane ];

	if ( !isdefined( p ) || p.size < 2 )
	{
		return undefined;
	}

	return p;
}

/* Number of attacker lanes to this site that really use different streets (1..3). */
pml_lane_count( site )
{
	n = 1;

	for ( k = 1; k < 3; k++ )
	{
		p = pml_lane_get( 0, site, k );

		if ( isdefined( p ) && isdefined( game[ "pml_lndiv" ][ site * 10 + k ] ) && game[ "pml_lndiv" ][ site * 10 + k ] >= 25 )
		{
			n = k + 1;
		}
	}

	return n;
}

/* Waypoint index at path-length fraction 'frac' (0 = spawn end, 1 = site end). -1 if there is no lane. */
pml_lane_idx( side, site, lane, frac )
{
	p = pml_lane_get( side, site, lane );

	if ( !isdefined( p ) )
	{
		return -1;
	}

	if ( frac <= 0 )
	{
		return p[ 0 ];
	}

	if ( frac >= 1 )
	{
		return p[ p.size - 1 ];
	}

	target = pml_plen( p ) * frac;
	cum = 0;

	for ( i = 1; i < p.size; i++ )
	{
		cum += distance( level.waypoints[ p[ i - 1 ] ].origin, level.waypoints[ p[ i ] ].origin );

		if ( cum >= target )
		{
			return p[ i ];
		}
	}

	return p[ p.size - 1 ];
}

pml_lane_pos( side, site, lane, frac )
{
	i = pml_lane_idx( side, site, lane, frac );

	if ( i < 0 )
	{
		return undefined;
	}

	return level.waypoints[ i ].origin;
}

/*
	Where the attackers' lane first becomes contestable: the first lane waypoint the defenders can reach
	no later than the attackers (path distance from each spawn), measured as a fraction of the lane.
*/
pml_lane_contact_frac( site, lane )
{
	p = pml_lane_get( 0, site, lane );

	if ( !isdefined( p ) )
	{
		return 0.55;
	}

	tot = pml_plen( p );
	cum = 0;

	for ( i = 1; i < p.size; i++ )
	{
		cum += distance( level.waypoints[ p[ i - 1 ] ].origin, level.waypoints[ p[ i ] ].origin );

		if ( game[ "pml_dD" ][ p[ i ] ] <= game[ "pml_dA" ][ p[ i ] ] + 150 )
		{
			return cum / tot;
		}
	}

	return 0.8;
}

pml_lane_contact_pos( site, lane )
{
	return pml_lane_pos( 0, site, lane, pml_lane_contact_frac( site, lane ) );
}

/* ---------------------------------------------------------------------------------------------
	Per-map play profiles (playbook chapters 9-14). Weights are in percent and sum to 100.
	Attack plays:  default, fast, split, fake, delay, smoke, adaptive
	Defence plays: balanced, antirush, passive, push, bait, denial
--------------------------------------------------------------------------------------------- */

pml_profile()
{
	if ( isdefined( level.pml_prof ) )
	{
		return level.pml_prof;
	}

	p = spawnstruct();
	p.map = getdvar( "mapname" );
	p.known = true;
	p.vertical = false;
	p.interior = false;
	p.longscope = true;
	p.aplays = [];
	p.aw = [];
	p.aid = [];
	p.dplays = [];
	p.dw = [];
	p.did = [];

	switch ( p.map )
	{
		case "mp_backlot":
			p.vertical = true;
			pml_add_a( p, "default", 28, "BL-A1" );
			pml_add_a( p, "fast", 14, "BL-A2" );
			pml_add_a( p, "split", 24, "BL-A3" );
			pml_add_a( p, "delay", 22, "BL-A4" );
			pml_add_a( p, "fake", 12, "BL-A4b" );
			pml_add_d( p, "balanced", 40, "BL-D1" );
			pml_add_d( p, "antirush", 30, "BL-D2" );
			pml_add_d( p, "passive", 30, "BL-D3" );
			break;

		case "mp_crash":
			p.vertical = true;
			pml_add_a( p, "default", 28, "CR-A1" );
			pml_add_a( p, "fast", 24, "CR-A2" );
			pml_add_a( p, "split", 24, "CR-A3" );
			pml_add_a( p, "fake", 24, "CR-A4" );
			pml_add_d( p, "balanced", 30, "CR-D1" );
			pml_add_d( p, "antirush", 30, "CR-D2" );
			pml_add_d( p, "bait", 40, "CR-D3" );
			break;

		case "mp_crossfire":
			pml_add_a( p, "default", 28, "CF-A1" );
			pml_add_a( p, "smoke", 22, "CF-A2" );
			pml_add_a( p, "split", 22, "CF-A3" );
			pml_add_a( p, "fake", 28, "CF-A4" );
			pml_add_d( p, "balanced", 30, "CF-D1" );
			pml_add_d( p, "denial", 30, "CF-D2" );
			pml_add_d( p, "bait", 40, "CF-D3" );
			break;

		case "mp_citystreets":
			p.longscope = false;
			pml_add_a( p, "default", 26, "DI-A1" );
			pml_add_a( p, "split", 26, "DI-A2" );
			pml_add_a( p, "adaptive", 24, "DI-A3" );
			pml_add_a( p, "delay", 24, "DI-A4" );
			pml_add_d( p, "balanced", 35, "DI-D1" );
			pml_add_d( p, "antirush", 30, "DI-D2" );
			pml_add_d( p, "push", 35, "DI-D3" );
			break;

		case "mp_strike":
			pml_add_a( p, "default", 28, "ST-A1" );
			pml_add_a( p, "fast", 26, "ST-A2" );
			pml_add_a( p, "split", 24, "ST-A3" );
			pml_add_a( p, "fake", 22, "ST-A4" );
			pml_add_d( p, "balanced", 35, "ST-D1" );
			pml_add_d( p, "antirush", 35, "ST-D2" );
			pml_add_d( p, "passive", 30, "ST-D3" );
			break;

		case "mp_vacant":
			p.interior = true;
			p.longscope = false;
			pml_add_a( p, "default", 36, "VA-A1" );
			pml_add_a( p, "split", 34, "VA-A2" );
			pml_add_a( p, "fake", 30, "VA-A3" );
			pml_add_d( p, "balanced", 40, "VA-D1" );
			pml_add_d( p, "antirush", 30, "VA-D2" );
			pml_add_d( p, "passive", 30, "VA-D3" );
			break;

		default:
			// any other map: generic playbook mix, no map claims
			p.known = false;
			pml_add_a( p, "default", 40, "GEN-A1" );
			pml_add_a( p, "split", 20, "GEN-A3" );
			pml_add_a( p, "fake", 20, "GEN-A4" );
			pml_add_a( p, "delay", 10, "GEN-A4b" );
			pml_add_a( p, "fast", 10, "GEN-A2" );
			pml_add_d( p, "balanced", 50, "GEN-D1" );
			pml_add_d( p, "antirush", 25, "GEN-D2" );
			pml_add_d( p, "passive", 25, "GEN-D3" );
			break;
	}

	level.pml_prof = p;
	return p;
}

pml_add_a( p, name, w, id )
{
	i = p.aplays.size;
	p.aplays[ i ] = name;
	p.aw[ i ] = w;
	p.aid[ i ] = id;
}

pml_add_d( p, name, w, id )
{
	i = p.dplays.size;
	p.dplays[ i ] = name;
	p.dw[ i ] = w;
	p.did[ i ] = id;
}

/*
	Weighted pick with conditioning. 'lastkey' holds the play used last round and 'failkey' how many rounds
	in a row it has failed. A play that failed once is half as likely, and one that failed twice in a row is
	dropped for a round (a team does not repeat a failed opening ten rounds in a row). Returns the index.
*/
pml_pick_weighted( names, weights, lastkey, failkey )
{
	total = 0;
	w = [];

	for ( i = 0; i < weights.size; i++ )
	{
		w[ i ] = weights[ i ];

		if ( isdefined( game[ lastkey ] ) && game[ lastkey ] == names[ i ] && isdefined( game[ failkey ] ) )
		{
			if ( game[ failkey ] >= 2 )
			{
				w[ i ] = 0;
			}
			else if ( game[ failkey ] == 1 )
			{
				w[ i ] = int( w[ i ] / 2 );
			}
		}

		total += w[ i ];
	}

	if ( total <= 0 )
	{
		return 0;
	}

	r = randomint( total );

	for ( i = 0; i < w.size; i++ )
	{
		if ( r < w[ i ] )
		{
			return i;
		}

		r -= w[ i ];
	}

	return 0;
}
