/*
	pmlbots - difficulty profiles.

	pml_difficulty: 1 Rookie, 2 Club, 3 Scrim, 4 Veteran, 5 Elite (default 4).
	Optional per-team override: pml_difficulty_allies / pml_difficulty_axis (0 = use pml_difficulty).

	Difficulty changes MOTOR SKILL and decision speed only (reaction, aim speed, aim error, how long a
	target is remembered, view cone, engagement range). It never grants hidden information:
	targets still come from Bot Warfare's visibility-traced perception.

	All numbers are tunable starting values chosen to look like human play, not measured human data
	(see docs/BOT_DESIGN.md). Each bot also gets a persistent random personality jitter so five bots
	never share identical reaction times or aim habits.
*/

pml_by( lv, a, b, c, d, e )
{
	if ( lv <= 1 )
	{
		return a;
	}

	if ( lv == 2 )
	{
		return b;
	}

	if ( lv == 3 )
	{
		return c;
	}

	if ( lv == 4 )
	{
		return d;
	}

	return e;
}

pml_level_for_team()
{
	lv = 4;

	if ( getdvar( "pml_difficulty" ) != "" )
	{
		lv = getdvarint( "pml_difficulty" );
	}

	// 0 = mixed lobby: every bot gets its own persistent level between Club and Elite
	if ( lv == 0 )
	{
		if ( !isdefined( self.pml_mixlv ) )
		{
			self.pml_mixlv = pml_by( randomint( 4 ), 2, 3, 4, 5 );
		}

		return self.pml_mixlv;
	}

	if ( lv < 0 )
	{
		lv = 4;
	}

	if ( isdefined( self.team ) )
	{
		o = getdvarint( "pml_difficulty_" + self.team );

		if ( o >= 1 && o <= 5 )
		{
			lv = o;
		}
	}

	if ( lv > 5 )
	{
		lv = 5;
	}

	return lv;
}

pml_difficulty_name( lv )
{
	return pml_by( lv, "Rookie", "Club", "Scrim", "Veteran", "Elite" );
}

pml_apply_profile()
{
	lv = self pml_level_for_team();

	// persistent personality: reaction/aim habits differ between bots
	if ( !isdefined( self.pml_jit ) )
	{
		self.pml_jit = randomfloatrange( 0.85, 1.20 );
		self.pml_aimjit = randomfloatrange( 0.80, 1.25 );
		self.pml_aggr = randomint( 100 );
	}

	j = self.pml_jit;
	a = self.pml_aimjit;
	s = self.bot_pers.skill;
	b = self.bot_pers.behavior;

	s.aim_time = pml_by( lv, 0.55, 0.38, 0.27, 0.19, 0.12 ) * j;
	s.init_react_time = int( pml_by( lv, 520, 400, 320, 260, 210 ) * j );
	s.reaction_time = int( pml_by( lv, 480, 360, 280, 220, 170 ) * j );
	s.no_trace_ads_time = pml_by( lv, 1200, 1400, 1600, 1800, 2000 );
	s.no_trace_look_time = pml_by( lv, 1200, 1600, 2000, 2500, 3000 );
	s.remember_time = pml_by( lv, 1000, 1600, 2300, 3000, 4000 );
	s.fov = pml_by( lv, 0.68, 0.62, 0.57, 0.53, 0.50 );
	s.dist_start = pml_by( lv, 1800, 2600, 3600, 4600, 6000 );
	s.dist_max = pml_by( lv, 3500, 5000, 7000, 9000, 12000 );
	s.spawn_time = pml_by( lv, 0.45, 0.30, 0.20, 0.12, 0.05 ) * j;
	s.help_dist = pml_by( lv, 600, 900, 1200, 1500, 1800 );
	s.semi_time = pml_by( lv, 0.55, 0.42, 0.33, 0.26, 0.20 ) * j;
	s.shoot_after_time = pml_by( lv, 0.50, 0.40, 0.30, 0.20, 0.12 ) * j;
	s.aim_offset_time = pml_by( lv, 1.2, 0.9, 0.7, 0.5, 0.4 );
	s.aim_offset_amount = pml_by( lv, 14, 10, 7, 5, 3.5 ) * a;
	s.bone_update_interval = pml_by( lv, 1.6, 1.2, 0.9, 0.7, 0.5 );
	s.bones = pml_by( lv, "j_spineupper,j_spineupper,j_ankle_le,j_ankle_ri", "j_spineupper,j_spineupper,j_spineupper,j_head", "j_spineupper,j_spineupper,j_head", "j_spineupper,j_head,j_spineupper,j_spineupper,j_head", "j_head,j_spineupper,j_head" );
	s.ads_fov_multi = 0.5;
	s.ads_aimspeed_multi = 0.5;

	// fraction of the aim error that never goes away (tracking wobble on moving targets)
	self.pml_resid = pml_by( lv, 0.55, 0.45, 0.35, 0.28, 0.20 );

	b.strafe = pml_by( lv, 10, 20, 30, 40, 50 );
	b.nade = 0;
	b.sprint = pml_by( lv, 50, 55, 60, 65, 70 );
	b.camp = 0;
	b.follow = 0;
	b.crouch = pml_by( lv, 15, 15, 12, 10, 10 );
	b.switch_weapon = 2;
	b.class = 2;
	b.jump = 0;
	b.quickscope = false;

	self.pml_level = lv;
}
