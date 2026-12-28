-- The parts of the game's own rooms (shared/gamerooms.lua): the walls, floors and furniture the game keeps
-- switched off until somebody asks. on = the fully upgraded room, off = everything else it could wear,
-- tint = the colour number of a part. Read from the game files, by room model, or by map file for one place.

DpsRoomParts = {
    ['apa_v_mp_h_01'] = {
        on = '',
        off = 'apart_hi_strip_c apart_hi_smokes_a apart_hi_smokes_c apart_hi_strip_a apart_hi_booze_b apart_hi_smokes_b apart_hi_strip_b apart_hi_booze_c apart_hi_booze_a',
    },
    ['apa_v_mp_h_02'] = {
        on = '',
        off = 'apart_hi_booze_b apart_hi_smokes_a apart_hi_smokes_c apart_hi_strip_a apart_hi_booze_a apart_hi_smokes_b apart_hi_strip_b apart_hi_booze_c apart_hi_strip_c',
    },
    ['apa_v_mp_h_03'] = {
        on = '',
        off = 'apart_hi_booze_b apart_hi_smokes_a apart_hi_smokes_c apart_hi_strip_a apart_hi_booze_a apart_hi_smokes_b apart_hi_strip_b apart_hi_booze_c apart_hi_strip_c',
    },
    ['apa_v_mp_h_04'] = {
        on = '',
        off = 'apart_hi_strip_c apart_hi_smokes_a apart_hi_smokes_c apart_hi_strip_a apart_hi_booze_b apart_hi_smokes_b apart_hi_strip_b apart_hi_booze_c apart_hi_booze_a',
    },
    ['apa_v_mp_h_05'] = {
        on = '',
        off = 'apart_hi_strip_c apart_hi_smokes_a apart_hi_smokes_c apart_hi_strip_a apart_hi_booze_b apart_hi_smokes_b apart_hi_strip_b apart_hi_booze_c apart_hi_booze_a',
    },
    ['apa_v_mp_h_06'] = {
        on = '',
        off = 'apart_hi_booze_b apart_hi_smokes_a apart_hi_smokes_c apart_hi_strip_a apart_hi_booze_a apart_hi_smokes_b apart_hi_strip_b apart_hi_booze_c apart_hi_strip_c',
    },
    ['apa_v_mp_h_07'] = {
        on = '',
        off = 'apart_hi_booze_b apart_hi_smokes_a apart_hi_smokes_c apart_hi_strip_a apart_hi_booze_a apart_hi_smokes_b apart_hi_strip_b apart_hi_booze_c apart_hi_strip_c',
    },
    ['apa_v_mp_h_08'] = {
        on = '',
        off = 'apart_hi_strip_c apart_hi_smokes_a apart_hi_smokes_c apart_hi_strip_a apart_hi_booze_b apart_hi_smokes_b apart_hi_strip_b apart_hi_booze_c apart_hi_booze_a',
    },
    ['apa_v_mp_stilts_a'] = {
        on = 'stilts_kitchen_window',
        off = 'apart_hi_strip_c apart_hi_smokes_a apart_hi_smokes_c apart_hi_booze_c apart_hi_booze_b apart_hi_smokes_b apart_hi_strip_b apart_hi_booze_a apart_hi_strip_a',
    },
    ['apa_v_mp_stilts_b'] = {
        on = '',
        off = 'apart_hi_strip_c apart_hi_smokes_a apart_hi_smokes_c apart_hi_strip_a apart_hi_booze_b apart_hi_smokes_b apart_hi_strip_b apart_hi_booze_c apart_hi_booze_a',
    },
    ['ba_dlc_int_01_ba'] = {
        on = 'int01_ba_security_upgrade int01_ba_equipment_setup int01_ba_equipment_upgrade int01_ba_style03 int01_ba_style03_podium int01_ba_clubname_01 int01_ba_dj01 int01_ba_booze_01 int01_ba_booze_02 int01_ba_booze_03 dj_01_lights_03 int01_ba_bar_content int01_ba_lights_screen int01_ba_screen int01_ba_trophy01 int01_ba_trophy02 int01_ba_trophy03 int01_ba_trophy04 int01_ba_trophy05 int01_ba_trophy07 int01_ba_trophy08 int01_ba_trophy09 int01_ba_trophy10 int01_ba_trophy11 int01_ba_dry_ice int01_ba_lightgrid_01',
        off = 'int01_ba_style01 int01_ba_style02 int01_ba_clubname_02 int01_ba_clubname_03 int01_ba_clubname_04 int01_ba_clubname_05 int01_ba_clubname_06 int01_ba_clubname_07 int01_ba_clubname_08 int01_ba_clubname_09 int01_ba_style02_podium int01_ba_style01_podium int01_ba_dj02 int01_ba_dj03 dj_01_lights_01 dj_01_lights_02 dj_01_lights_04 dj_02_lights_02 dj_02_lights_03 dj_02_lights_04 dj_02_lights_01 dj_03_lights_03 dj_03_lights_04 dj_03_lights_01 dj_03_lights_02 dj_04_lights_02 dj_04_lights_01 dj_04_lights_03 dj_04_lights_04 int01_ba_dj04 int01_ba_clutter light_rigs_off int01_ba_deliverytruck int01_ba_trad_lights int01_ba_worklamps',
    },
    ['ba_dlc_int_02_ba'] = {
        on = 'int02_ba_floor01 int02_ba_floor02 int02_ba_floor03 int02_ba_floor04 int02_ba_floor05 int02_ba_sec_upgrade_grg int02_ba_equipment_upgrade int02_ba_truckmod int02_ba_sec_upgrade_strg int02_ba_sec_desks_l2345 int02_ba_sec_upgrade_desk int02_ba_sec_upgrade_desk02 int02_ba_deskpc int02_ba_cash_eqp int02_ba_coke_eqp int02_ba_meth_eqp int02_ba_weed_eqp int02_ba_forged_eqp int02_ba_clutterstuff',
        off = 'int02_ba_coke01 int02_ba_coke02 int02_ba_meth01 int02_ba_meth02 int02_ba_meth03 int02_ba_meth04 int02_ba_weed01 int02_ba_weed02 int02_ba_weed03 int02_ba_weed04 int02_ba_weed05 int02_ba_weed06 int02_ba_weed07 int02_ba_weed08 int02_ba_weed09 int02_ba_weed10 int02_ba_weed11 int02_ba_weed12 int02_ba_weed13 int02_ba_weed14 int02_ba_weed15 int02_ba_weed16 int02_ba_forged01 int02_ba_forged02 int02_ba_forged03 int02_ba_forged04 int02_ba_forged05 int02_ba_forged06 int02_ba_forged07 int02_ba_forged08 int02_ba_forged09 int02_ba_forged10 int02_ba_forged11 int02_ba_forged12 int02_ba_cash01 int02_ba_cash02 int02_ba_cash03 int02_ba_cash04 int02_ba_cash05 int02_ba_cash06 int02_ba_cash07 int02_ba_cash08 int02_ba_storage_blocker int02_ba_garage_blocker int02_ba_fanblocker01 int02_ba_sec_desks_l1',
    },
    ['ba_dlc_int_03_ba'] = {
        on = 'int_03_ba_drone int_03_ba_weapons_mod int_03_ba_tint int_03_ba_design_01 int_03_ba_bikemod int_03_ba_light_rig1',
        off = 'int_03_ba_design_02 int_03_ba_design_03 int_03_ba_design_04 int_03_ba_design_05 int_03_ba_design_07 int_03_ba_design_08 int_03_ba_design_09 int_03_ba_design_10 int_03_ba_design_06 int_03_ba_design_13 int_03_ba_design_14 int_03_ba_design_15 int_03_ba_design_11 int_03_ba_design_12 int_03_ba_design_19 int_03_ba_design_20 int_03_ba_design_16 int_03_ba_design_17 int_03_ba_design_18 int_03_ba_design_25 int_03_ba_design_21 int_03_ba_design_22 int_03_ba_design_23 int_03_ba_design_24 int_03_ba_light_rig2 int_03_ba_light_rig3 int_03_ba_light_rig4 int_03_ba_light_rig5 int_03_ba_light_rig6 int_03_ba_light_rig7 int_03_ba_light_rig8 int_03_ba_light_rig9',
        tint = { int_03_ba_tint = 1 },
    },
    ['bkr_biker_dlc_int_01'] = {
        on = 'mod_booth walls_02 furnishings_02 decorative_02 mural_01 gun_locker',
        off = 'no_mod_booth walls_01 furnishings_01 decorative_01 mural_02 mural_03 mural_04 mural_05 mural_06 mural_07 mural_08 mural_09 no_gun_locker meth_stash1 meth_stash2 meth_stash3 coke_stash1 coke_stash2 coke_stash3 weed_stash1 weed_stash2 weed_stash3 cash_stash1 cash_stash2 cash_stash3 id_stash1 id_stash2 id_stash3 counterfeit_stash1 counterfeit_stash2 counterfeit_stash3',
        tint = { furnishings_02 = 3, walls_02 = 1 },
    },
    ['bkr_biker_dlc_int_02'] = {
        on = 'mod_booth walls_02 lower_walls_default furnishings_02 decorative_02 mural_09 gun_locker',
        off = 'walls_01 furnishings_01 decorative_01 no_mod_booth mural_01 mural_02 mural_03 mural_04 mural_05 mural_06 mural_07 mural_08 no_gun_locker cash_small cash_medium cash_large counterfeit_small counterfeit_medium counterfeit_large id_small id_medium id_large weed_small weed_medium weed_large coke_small coke_medium coke_large meth_small meth_medium meth_large',
        tint = { lower_walls_default = 8, walls_02 = 8, furnishings_02 = 8 },
    },
    ['bkr_biker_dlc_int_ware01'] = {
        on = 'meth_lab_upgrade meth_lab_production meth_lab_security_high meth_lab_setup',
        off = 'meth_lab_basic meth_lab_empty',
    },
    ['bkr_biker_dlc_int_ware02'] = {
        on = 'weed_upgrade_equip weed_drying weed_security_upgrade weed_production weed_set_up weed_chairs weed_growtha_stage3 weed_hosea light_growtha_stage23_upgrade weed_growthb_stage3 weed_hoseb light_growthb_stage23_upgrade weed_growthc_stage3 weed_hosec light_growthc_stage23_upgrade weed_growthd_stage3 weed_hosed light_growthd_stage23_upgrade weed_growthe_stage3 weed_hosee light_growthe_stage23_upgrade weed_growthf_stage3 weed_hosef light_growthf_stage23_upgrade weed_growthg_stage3 weed_hoseg light_growthg_stage23_upgrade weed_growthh_stage3 weed_hoseh light_growthh_stage23_upgrade weed_growthi_stage3 weed_hosei light_growthi_stage23_upgrade',
        off = 'weed_growtha_stage1 weed_growtha_stage2 weed_standard_equip weed_growthb_stage1 weed_growthb_stage2 weed_growthc_stage1 weed_growthc_stage2 weed_growthd_stage2 weed_growthd_stage1 weed_growthe_stage2 weed_growthe_stage1 weed_growthf_stage1 weed_growthf_stage2 weed_growthg_stage1 weed_growthg_stage2 weed_growthh_stage1 weed_growthh_stage2 weed_growthi_stage1 weed_growthi_stage2 light_growtha_stage23_standard light_growthb_stage23_standard light_growthc_stage23_standard light_growthd_stage23_standard light_growthe_stage23_standard light_growthf_stage23_standard light_growthg_stage23_standard light_growthh_stage23_standard light_growthi_stage23_standard weed_low_security',
    },
    ['bkr_biker_dlc_int_ware03'] = {
        on = 'security_high equipment_upgrade production_upgrade set_up table_equipment_upgrade coke_press_upgrade coke_cut_02 coke_cut_01 coke_cut_03 coke_cut_04 coke_cut_05',
        off = 'security_low equipment_basic production_basic table_equipment coke_press_basic',
    },
    ['bkr_biker_dlc_int_ware04'] = {
        on = 'counterfeit_security counterfeit_upgrade_equip counterfeit_setup counterfeit_cashpile100a counterfeit_cashpile100b counterfeit_cashpile100c counterfeit_cashpile100d dryera_on dryerb_on dryerc_on dryerd_on money_cutter special_chairs',
        off = 'counterfeit_standard_equip counterfeit_cashpile20a counterfeit_cashpile10a counterfeit_cashpile20b counterfeit_cashpile20c counterfeit_cashpile20d counterfeit_cashpile10b counterfeit_cashpile10c counterfeit_cashpile10d counterfeit_low_security counterfeit_standard_equip_no_prod counterfeit_upgrade_equip_no_prod dryera_off dryerb_off dryerc_off dryerd_off dryera_open dryerb_open dryerc_open dryerd_open',
    },
    ['bkr_biker_dlc_int_ware05'] = {
        on = 'equipment_upgrade production security_high set_up clutter interior_upgrade chair01 chair02 chair03 chair04 chair05 chair06 chair07',
        off = 'equipment_basic security_low interior_basic',
    },
    ['ch_dlc_arcade'] = {
        on = 'entity_set_arcade_set_ceiling_flat entity_set_constant_geometry entity_set_screens entity_set_big_screen entity_set_arcade_set_plugs_cables entity_set_mural_neon_option_05 entity_set_mural_option_05 entity_set_floor_option_01 entity_set_arcade_set_trophy_claw entity_set_arcade_set_trophy_monkey entity_set_arcade_set_trophy_patriot entity_set_arcade_set_trophy_brawler entity_set_arcade_set_trophy_retro entity_set_arcade_set_trophy_racer entity_set_arcade_set_trophy_love entity_set_arcade_set_trophy_cabs entity_set_arcade_set_trophy_gunner entity_set_arcade_set_trophy_teller entity_set_arcade_set_trophy_strife entity_set_arcade_set_trophy_king entity_set_plushie_07 entity_set_plushie_08 entity_set_plushie_09 entity_set_plushie_01 entity_set_plushie_02 entity_set_plushie_03 entity_set_plushie_04 entity_set_plushie_05 entity_set_plushie_06',
        off = 'entity_set_arcade_set_ceiling_beams entity_set_arcade_set_derelict entity_set_arcade_set_streetx4 entity_set_arcade_set_derelict_clean_up entity_set_arcade_set_derelict_carpet entity_set_arcade_set_ceiling_mirror entity_set_hip_light_no_neon entity_set_ret_light_no_neon entity_set_mural_neon_option_01 entity_set_mural_neon_option_02 entity_set_mural_neon_option_03 entity_set_mural_neon_option_04 entity_set_mural_neon_option_06 entity_set_mural_neon_option_07 entity_set_mural_neon_option_08 entity_set_mural_option_08 entity_set_mural_option_07 entity_set_mural_option_06 entity_set_floor_option_08 entity_set_floor_option_07 entity_set_floor_option_06 entity_set_floor_option_05 entity_set_mural_option_04 entity_set_mural_option_03 entity_set_mural_option_01 entity_set_floor_option_04 entity_set_floor_option_03 entity_set_floor_option_02 entity_set_mural_option_02',
    },
    ['ch_dlc_casino_back'] = {
        on = '',
        off = 'casino_back_laundry_damage',
    },
    ['ch_dlc_casino_heist'] = {
        on = 'set_casino_bar_chairs',
        off = '',
    },
    ['ch_dlc_casino_vault'] = {
        on = 'set_vault_door set_vault_dressing set_spawn_group1 set_vault_cash_01',
        off = 'set_vault_door_closed set_vault_door_broken set_spawn_group2 set_vault_cash_02 set_vault_art_01 set_vault_art_02 set_vault_gold_01 set_vault_gold_02 set_vault_diamonds_01 set_vault_diamonds_02',
    },
    ['ch_dlc_plan'] = {
        on = 'set_plan_setup set_plan_casino set_plan_computer set_plan_keypad set_plan_hacker set_plan_weapons set_plan_mechanic set_plan_vault set_plan_bed set_plan_garage set_plan_plans set_plan_scribbles',
        off = 'set_plan_wall set_plan_pre_setup set_plan_no_bed set_plan_arcade_x4 set_plan_plastic_explosives set_plan_cockroaches set_plan_electric_drill set_plan_vault_drill set_plan_vault_laser set_plan_stealth_outfits set_plan_hacking_device set_plan_gruppe_sechs_outfits set_plan_fireman_helmet set_plan_drone_parts set_plan_vault_keycard_01a set_plan_swipe_card_01b set_plan_swipe_card_01a set_plan_vault_drill_alt set_plan_vault_laser_alt',
    },
    ['ch_dlc_tunnel'] = {
        on = '',
        off = 'set_tunnel_collapse',
    },
    ['ex_int_office_01a_dlc'] = {
        on = 'office_chairs',
        off = 'office_booze room_blocker cash_set_10 cash_set_09 cash_set_08 cash_set_07 cash_set_06 cash_set_05 cash_set_04 cash_set_03 cash_set_02 cash_set_01 cash_set_11 cash_set_12 cash_set_13 cash_set_14 cash_set_15 cash_set_16 cash_set_17 cash_set_18 cash_set_19 cash_set_20 cash_set_21 cash_set_22 cash_set_23 cash_set_24 swag_drugbags swag_booze_cigs swag_electronic swag_drugstatue swag_ivory swag_pills swag_jewelwatch swag_furcoats swag_silver swag_art swag_guns swag_med swag_gems swag_drugbags2 swag_booze_cigs2 swag_electronic2 swag_drugstatue2 swag_ivory2 swag_pills2 swag_jewelwatch2 swag_furcoats2 swag_silver2 swag_art2 swag_guns2 swag_med2 swag_gems2 swag_drugbags3 swag_booze_cigs3 swag_med3 swag_drugstatue3 swag_ivory3 swag_pills3 swag_electronic3 swag_furcoats3 swag_silver3 swag_art3 swag_guns3 swag_jewelwatch3 swag_gems3 swag_counterfeit2 swag_counterfeit3 swag_counterfeit',
    },
    ['ex_int_office_01b_dlc'] = {
        on = 'office_chairs',
        off = 'office_booze room_blocker cash_set_01 cash_set_02 cash_set_03 cash_set_04 cash_set_05 cash_set_06 cash_set_07 cash_set_08 cash_set_10 cash_set_09 cash_set_11 cash_set_12 cash_set_13 cash_set_14 cash_set_15 cash_set_16 cash_set_17 cash_set_18 cash_set_19 cash_set_20 cash_set_21 cash_set_22 cash_set_23 cash_set_24 swag_drugbags swag_booze_cigs swag_electronic swag_drugstatue swag_ivory swag_pills swag_jewelwatch swag_furcoats swag_silver swag_art swag_guns swag_med swag_gems swag_drugbags2 swag_booze_cigs2 swag_electronic2 swag_drugstatue2 swag_ivory2 swag_pills2 swag_jewelwatch2 swag_furcoats2 swag_silver2 swag_art2 swag_guns2 swag_med2 swag_gems2 swag_gems3 swag_guns3 swag_med3 swag_drugstatue3 swag_ivory3 swag_pills3 swag_electronic3 swag_furcoats3 swag_silver3 swag_art3 swag_booze_cigs3 swag_jewelwatch3 swag_drugbags3 swag_counterfeit2 swag_counterfeit3 swag_counterfeit',
    },
    ['ex_int_office_01c_dlc'] = {
        on = 'office_chairs',
        off = 'office_booze room_blocker cash_set_10 cash_set_09 cash_set_08 cash_set_07 cash_set_06 cash_set_05 cash_set_04 cash_set_03 cash_set_02 cash_set_01 cash_set_11 cash_set_12 cash_set_13 cash_set_14 cash_set_15 cash_set_16 cash_set_17 cash_set_18 cash_set_19 cash_set_20 cash_set_21 cash_set_22 cash_set_23 cash_set_24 swag_drugbags swag_booze_cigs swag_electronic swag_drugstatue swag_ivory swag_pills swag_jewelwatch swag_furcoats swag_silver swag_art swag_guns swag_med swag_gems swag_drugbags2 swag_booze_cigs2 swag_electronic2 swag_drugstatue2 swag_ivory2 swag_pills2 swag_jewelwatch2 swag_furcoats2 swag_silver2 swag_art2 swag_guns2 swag_med2 swag_gems2 swag_gems3 swag_guns3 swag_med3 swag_drugstatue3 swag_ivory3 swag_pills3 swag_electronic3 swag_furcoats3 swag_silver3 swag_art3 swag_booze_cigs3 swag_jewelwatch3 swag_drugbags3 swag_counterfeit2 swag_counterfeit3 swag_counterfeit',
    },
    ['ex_int_office_02a_dlc'] = {
        on = 'office_chairs',
        off = 'office_booze room_blocker cash_set_01 cash_set_02 cash_set_03 cash_set_04 cash_set_05 cash_set_06 cash_set_07 cash_set_08 cash_set_09 cash_set_10 cash_set_11 cash_set_12 cash_set_13 cash_set_14 cash_set_15 cash_set_16 cash_set_17 cash_set_18 cash_set_19 cash_set_20 cash_set_21 cash_set_22 cash_set_23 cash_set_24 swag_drugbags swag_booze_cigs swag_electronic swag_drugstatue swag_ivory swag_pills swag_jewelwatch swag_furcoats swag_silver swag_art swag_guns swag_med swag_gems swag_drugbags2 swag_booze_cigs2 swag_electronic2 swag_drugstatue2 swag_ivory2 swag_pills2 swag_jewelwatch2 swag_furcoats2 swag_silver2 swag_art2 swag_guns2 swag_med2 swag_gems2 swag_gems3 swag_guns3 swag_med3 swag_drugstatue3 swag_ivory3 swag_pills3 swag_electronic3 swag_furcoats3 swag_silver3 swag_art3 swag_booze_cigs3 swag_jewelwatch3 swag_drugbags3 swag_counterfeit2 swag_counterfeit3 swag_counterfeit',
    },
    ['ex_int_office_02b_dlc'] = {
        on = 'office_chairs',
        off = 'room_blocker office_booze cash_set_01 cash_set_02 cash_set_03 cash_set_04 cash_set_05 cash_set_06 cash_set_07 cash_set_08 cash_set_09 cash_set_10 cash_set_11 cash_set_12 cash_set_13 cash_set_14 cash_set_15 cash_set_16 cash_set_17 cash_set_18 cash_set_19 cash_set_20 cash_set_21 cash_set_22 cash_set_23 cash_set_24 swag_drugbags swag_booze_cigs swag_electronic swag_drugstatue swag_ivory swag_pills swag_jewelwatch swag_furcoats swag_silver swag_art swag_guns swag_med swag_gems swag_drugbags2 swag_booze_cigs2 swag_electronic2 swag_drugstatue2 swag_ivory2 swag_pills2 swag_jewelwatch2 swag_furcoats2 swag_silver2 swag_art2 swag_guns2 swag_med2 swag_gems2 swag_gems3 swag_guns3 swag_med3 swag_drugstatue3 swag_ivory3 swag_pills3 swag_electronic3 swag_furcoats3 swag_silver3 swag_art3 swag_booze_cigs3 swag_jewelwatch3 swag_drugbags3 swag_counterfeit2 swag_counterfeit3 swag_counterfeit',
    },
    ['ex_int_office_02c_dlc'] = {
        on = 'office_chairs',
        off = 'room_blocker office_booze cash_set_01 cash_set_02 cash_set_03 cash_set_04 cash_set_05 cash_set_06 cash_set_07 cash_set_08 cash_set_09 cash_set_10 cash_set_11 cash_set_12 cash_set_13 cash_set_14 cash_set_15 cash_set_16 cash_set_17 cash_set_18 cash_set_19 cash_set_20 cash_set_21 cash_set_22 cash_set_23 cash_set_24 swag_drugbags swag_booze_cigs swag_electronic swag_drugstatue swag_ivory swag_pills swag_jewelwatch swag_furcoats swag_silver swag_art swag_guns swag_med swag_gems swag_drugbags2 swag_booze_cigs2 swag_electronic2 swag_drugstatue2 swag_ivory2 swag_pills2 swag_jewelwatch2 swag_furcoats2 swag_silver2 swag_art2 swag_guns2 swag_med2 swag_gems2 swag_gems3 swag_guns3 swag_med3 swag_drugstatue3 swag_ivory3 swag_pills3 swag_electronic3 swag_furcoats3 swag_silver3 swag_art3 swag_booze_cigs3 swag_jewelwatch3 swag_drugbags3 swag_counterfeit2 swag_counterfeit3 swag_counterfeit',
    },
    ['ex_int_office_03a_dlc'] = {
        on = 'office_chairs',
        off = 'office_booze room_blocker cash_set_01 cash_set_02 cash_set_03 cash_set_04 cash_set_05 cash_set_06 cash_set_07 cash_set_08 cash_set_09 cash_set_10 cash_set_11 cash_set_12 cash_set_13 cash_set_14 cash_set_15 cash_set_16 cash_set_17 cash_set_18 cash_set_19 cash_set_20 cash_set_21 cash_set_22 cash_set_23 cash_set_24 swag_drugbags swag_booze_cigs swag_electronic swag_drugstatue swag_ivory swag_pills swag_jewelwatch swag_furcoats swag_silver swag_art swag_guns swag_med swag_gems swag_drugbags2 swag_booze_cigs2 swag_electronic2 swag_drugstatue2 swag_ivory2 swag_pills2 swag_jewelwatch2 swag_furcoats2 swag_silver2 swag_art2 swag_guns2 swag_med2 swag_gems2 swag_gems3 swag_guns3 swag_med3 swag_drugstatue3 swag_ivory3 swag_pills3 swag_electronic3 swag_furcoats3 swag_silver3 swag_art3 swag_booze_cigs3 swag_jewelwatch3 swag_drugbags3 swag_counterfeit2 swag_counterfeit3 swag_counterfeit',
    },
    ['ex_int_office_03b_dlc'] = {
        on = 'office_chairs',
        off = 'office_booze room_blocker cash_set_01 cash_set_02 cash_set_03 cash_set_04 cash_set_05 cash_set_06 cash_set_07 cash_set_08 cash_set_09 cash_set_10 cash_set_11 cash_set_12 cash_set_13 cash_set_14 cash_set_15 cash_set_16 cash_set_17 cash_set_18 cash_set_19 cash_set_20 cash_set_21 cash_set_22 cash_set_23 cash_set_24 swag_drugbags swag_booze_cigs swag_electronic swag_drugstatue swag_ivory swag_pills swag_jewelwatch swag_furcoats swag_silver swag_art swag_guns swag_med swag_gems swag_drugbags2 swag_booze_cigs2 swag_electronic2 swag_drugstatue2 swag_ivory2 swag_pills2 swag_jewelwatch2 swag_furcoats2 swag_silver2 swag_art2 swag_guns2 swag_med2 swag_gems2 swag_gems3 swag_guns3 swag_med3 swag_drugstatue3 swag_ivory3 swag_pills3 swag_electronic3 swag_furcoats3 swag_silver3 swag_art3 swag_booze_cigs3 swag_jewelwatch3 swag_drugbags3 swag_counterfeit2 swag_counterfeit3 swag_counterfeit',
    },
    ['ex_int_office_03c_dlc'] = {
        on = 'office_chairs',
        off = 'office_booze room_blocker cash_set_01 cash_set_02 cash_set_03 cash_set_04 cash_set_05 cash_set_06 cash_set_07 cash_set_08 cash_set_09 cash_set_10 cash_set_11 cash_set_12 cash_set_13 cash_set_14 cash_set_15 cash_set_16 cash_set_17 cash_set_18 cash_set_19 cash_set_20 cash_set_21 cash_set_22 cash_set_23 cash_set_24 swag_drugbags swag_booze_cigs swag_electronic swag_drugstatue swag_ivory swag_pills swag_jewelwatch swag_furcoats swag_silver swag_art swag_guns swag_med swag_gems swag_drugbags2 swag_booze_cigs2 swag_electronic2 swag_drugstatue2 swag_ivory2 swag_pills2 swag_jewelwatch2 swag_furcoats2 swag_silver2 swag_art2 swag_guns2 swag_med2 swag_gems2 swag_counterfeit2 swag_counterfeit swag_med3 swag_drugstatue3 swag_ivory3 swag_pills3 swag_electronic3 swag_furcoats3 swag_silver3 swag_art3 swag_booze_cigs3 swag_jewelwatch3 swag_drugbags3 swag_gems3 swag_counterfeit3 swag_guns3',
    },
    ['gr_grdlc_int_02'] = {
        on = 'upgrade_bunker_set upgrade_bunker_set_more bunker_style_c office_upgrade_set gun_locker_upgrade security_upgrade gun_range_lights gun_schematic_set',
        off = 'standard_bunker_set bunker_style_a bunker_style_b office_blocker_set gun_range_blocker_set standard_security_set gun_wall_blocker standard_bunker_set_more',
    },
    ['h4_dlc_int_02_h4'] = {
        on = 'int01_ba_security_upgrade int01_ba_equipment_setup int01_ba_equipment_upgrade int01_ba_style02_podium int01_ba_dj01 dj_01_lights_04 int01_ba_bar_content int01_ba_lights_screen int01_ba_screen int01_ba_dry_ice int01_ba_lightgrid_01 entityset_dj_lighting',
        off = 'int01_ba_dj02 int01_ba_dj03 dj_01_lights_01 dj_01_lights_02 dj_01_lights_03 dj_02_lights_02 dj_02_lights_03 dj_02_lights_04 dj_02_lights_01 dj_03_lights_03 dj_03_lights_04 dj_03_lights_01 dj_03_lights_02 dj_04_lights_02 dj_04_lights_01 dj_04_lights_03 dj_04_lights_04 int01_ba_dj04 light_rigs_off int01_ba_dj_palms_trax int01_ba_dj_keinemusik int01_ba_dj_moodyman',
    },
    ['h4_dlc_island_vault'] = {
        on = 'files_set bonds_set panther_set',
        off = 'pink_diamond_set pearl_necklace_set tequila_set',
    },
    ['h4_int_sub_h4'] = {
        on = 'entity_set_weapons entity_set_guide entity_set_hatch_lights_on entity_set_acetylene entity_set_plasma entity_set_fingerprint entity_set_suppressors entity_set_jammer entity_set_demolition',
        off = 'entity_set_brig entity_set_hatch_lights_off',
    },
    ['hei_dlc_apart_high2_new'] = {
        on = '',
        off = 'apart_hi_booze_b apart_hi_strip_b apart_hi_smokes_b apart_hi_booze_a apart_hi_smokes_c apart_hi_strip_a apart_hi_smokes_a apart_hi_booze_c apart_hi_strip_c',
    },
    ['hei_dlc_apart_high_new'] = {
        on = '',
        off = 'apart_hi_booze_a apart_hi_booze_b apart_hi_booze_c apart_hi_smokes_a apart_hi_smokes_b apart_hi_smokes_c apart_hi_strip_a apart_hi_strip_b apart_hi_strip_c',
    },
    ['imp_impexp_int_01'] = {
        on = 'garage_decor_04 lighting_option01 numbering_style01_n1',
        off = 'garage_decor_01 garage_decor_02 garage_decor_03 lighting_option02 lighting_option03 lighting_option04 lighting_option05 lighting_option06 lighting_option07 lighting_option08 lighting_option09 numbering_style02_n1 numbering_style03_n1 numbering_style04_n1 numbering_style05_n1 numbering_style06_n1 numbering_style07_n1 numbering_style08_n1 numbering_style09_n1 numbering_style05_n2 numbering_style02_n2 numbering_style03_n2 numbering_style04_n2 numbering_style09_n2 numbering_style06_n2 numbering_style07_n2 numbering_style08_n2 numbering_style01_n2 numbering_style05_n3 numbering_style02_n3 numbering_style03_n3 numbering_style04_n3 numbering_style09_n3 numbering_style06_n3 numbering_style07_n3 numbering_style08_n3 numbering_style01_n3',
    },
    ['imp_impexp_int_02'] = {
        on = 'pump_01 pump_02 pump_03 pump_04 pump_05 pump_06 pump_07 pump_08',
        off = '',
    },
    ['imp_impexp_intwaremed'] = {
        on = 'branded_style_set car_floor_hatch',
        off = 'urban_style_set basic_style_set door_blocker',
    },
    ['imp_imptexp_mod_int_01'] = {
        on = 'floor_vinyl_18',
        off = 'floor_vinyl_10 floor_vinyl_01 floor_vinyl_02 floor_vinyl_03 floor_vinyl_04 floor_vinyl_05 floor_vinyl_06 floor_vinyl_07 floor_vinyl_08 floor_vinyl_09 floor_vinyl_11 floor_vinyl_12 floor_vinyl_13 floor_vinyl_14 floor_vinyl_15 floor_vinyl_16 floor_vinyl_17 floor_vinyl_19',
    },
    ['m23_1_dlc_int_01_m23_1'] = {
        on = 'control_1 control_2 control_3 weapons_mod vehicle_mod shell_tint touch_screen thruster_dock',
        off = 'gold_bling seat_no_thruster seat_no_screen',
        tint = { shell_tint = 1 },
    },
    ['m23_1_dlc_int_02_m23_1'] = {
        on = 'entity_set_plus entity_set_backdrop_frames entity_set_stairs entity_set_signs',
        off = 'entity_set_no_plus',
    },
    ['m23_1_dlc_int_03_m23_1'] = {
        on = 'entity_set_levers entity_set_lift_lights entity_set_weapons entity_set_crates',
        off = '',
    },
    ['m23_2_dlc_int_casinobase'] = {
        on = 'entity_set_int1_m232_elevator_doors',
        off = '',
    },
    ['m23_2_dlc_int_garage'] = {
        on = 'set_level_b1',
        off = 'set_level_b2 set_level_b3 set_level_b4 set_level_b5',
    },
    ['m23_2_dlc_int_salvage'] = {
        on = 'set_mechanic_upgrade set_safe_upgrade set_car_lift_01_down set_car_lift_02_down set_tint_b set_uv_plan_rt set_trophy_badge set_trophy_jersey set_trophy_chips set_trophy_sub set_trophy_anchor',
        off = 'set_mechanic_basic set_car_lift_01_up set_safe_basic set_car_lift_02_up set_card_casino set_armor_crate set_bag_panic set_bag_coastguard set_guncase set_case_hdd set_bag_rappel set_bag_scuba set_box_sanitation set_sonar set_crate_mask set_card_maze set_bolt_cutter set_box_flares set_case_teargas set_blowtorch',
        tint = { set_tint_b = 1 },
    },
    ['m23_2_int_counterfeit'] = {
        on = 'set_tints set_door_right set_door_left',
        off = '',
    },
    ['m23_2_int_warehouse'] = {
        on = 'mp2023_02_dlc_int_6_cb',
        off = '',
    },
    ['m24_1_dlc_int_bounty'] = {
        on = 'set_staff_upgrade set_staff_upgrade_branding set_branding set_style_03 set_gunsafe_on set_new_plant set_trophy_100x set_trophy_24x set_trophy_10x',
        off = 'set_style_01 set_style_02 set_gunsafe_off set_quarters_closed_s2 set_quarters_closed_s1 set_quarters_closed_s3 set_no_staff',
    },
    ['m24_2_int_hacker_basement'] = {
        on = 'set_pent_rob_idol_02 set_pent_rob_egg set_pent_rob_idol_01 set_zanc_scarab set_whistle_drive set_cargo set_pent_emp set_pent_drone set_zanc_armor set_zanc_keycard set_smartkey set_thermal set_rc_controller set_malware_drive set_sonar',
        off = '',
    },
    ['m24_2_int_office_gen'] = {
        on = 'set_bed set_laptop set_ammo set_intel set_weapons set_24_2 collision_9k04j35',
        off = 'collision_z9mhn5',
    },
    ['m25_1_int_tycoon_car_wash'] = {
        on = 'set_carwash_tints',
        off = '',
    },
    ['m25_1_int_tycoon_smoke_heli'] = {
        on = 'set_smoke set_smoke_tint',
        off = 'set_heli set_heli_tint',
    },
    ['m25_2_int_mansion'] = {
        on = 'set_style_cali set_style_cali_tint set_elev_cali set_art_coastal set_trophy_planter set_shelving_planter set_trophy_shelves set_wallpaper_deco set_ai_tablets_03',
        off = 'set_style_loft set_style_holly set_arcade_blocker set_podium_blocker set_elev_loft set_elev_holly set_michael_card set_afterparty set_ai_tablets_01 set_ai_tablets_02 set_wallpaper_rustic set_wallpaper_coastal set_wallpaper_subtle set_wallpaper_safari set_wallpaper_popart set_art_loft set_art_regency set_pet_cat set_pet_dog set_michael_poster set_style_loft_tint set_style_reg_tint set_loft_podium_blocker set_loft_arcade_blocker set_reg_arcade_blocker set_reg_podium_blocker set_loft_trophy_planter set_loft_shelving_planter set_reg_shelving_planter set_reg_trophy_planter set_step_collision set_xmas set_halloween set_lunar set_birthday',
        tint = { set_style_cali_tint = 0 },
    },
    ['m25_2_int_mansion_2'] = {
        on = 'set_elev_std set_base_ai_tablets_03 set_base_vault_09 set_vault_door_open',
        off = 'set_armory_blocker set_mod_blocker set_base_ai_tablets set_base_ai_tablets_01 set_base_ai_tablets_02 set_base_vault_01 set_base_vault_02 set_base_vault_03 set_base_vault_04 set_base_vault_05 set_base_vault_06 set_base_vault_07 set_base_vault_08 set_base_vault_00 set_vault_door_closed set_access_blocker set_base_xmas set_base_halloween set_base_new_year',
    },
    ['m25_2_int_mansion_garage'] = {
        on = 'set_gar_ai_tablets_03',
        off = 'set_gar_podium_blocker set_gar_mod_blocker set_gar_ai_tablets set_gar_ai_tablets_01 set_gar_ai_tablets_02',
    },
    ['m26_1_int_art_worshop'] = {
        on = 'set_card set_drills set_hazmat set_hacking set_tactical set_mail_suits set_vault_door set_glass_cutter set_street_weapons set_stealth_weapons set_military_weapons set_emp set_tracker set_manhole set_vault_hacking_angel set_hacking_usb set_chair_easel set_chair_desk set_thermite',
        off = 'set_vault_hacking_og set_vault_hacking_haviland',
    },
    ['m26_1_int_exhibition_basement'] = {
        on = 'set_station_2 set_lock_box set_code_computer set_keypads_basement collision_8p4piob set_locker_lights set_lazer_switches set_cameras_03',
        off = 'set_station_1 set_red_sec_lights',
    },
    ['m26_1_int_exhibition_room'] = {
        on = 'set_exhibit_dressing set_exhibit_walls set_exhibit_robbable set_background_art set_keypads_exhibit set_cameras_02 set_glass_pane set_camera_button set_alarm_panel set_tvs',
        off = 'set_shutter',
    },
    ['m26_1_int_loading_bay_tunnel'] = {
        on = 'set_keypads_loading_bay set_cameras_04 set_mule_cargo',
        off = '',
    },
    ['m26_1_int_sewers_access'] = {
        on = '',
        off = 'set_gate_01c set_gate_02c set_gate_03a set_gate_04b set_gate_05a set_gate_06d set_gate_01b set_gate_01a set_gate_02b set_gate_02a set_gate_03b set_gate_03c set_gate_03d set_gate_03e set_gate_04e set_gate_04c set_gate_05c set_gate_05e set_gate_06c set_gate_06e',
    },
    ['reh_dlc_int_03_sum2'] = {
        on = 'entity_set_office entity_set_light_option_3 entity_set_tint_options',
        off = 'entity_set_light_option_1 entity_set_light_option_2',
    },
    ['reh_dlc_int_04_sum2'] = {
        on = 'entity_set_style_5',
        off = 'entity_set_style_2 entity_set_style_4 entity_set_style_3 entity_set_style_1',
    },
    ['sf_dlc_garage_sec'] = {
        on = 'entity_set_wallpaper_08 entity_set_art_1 entity_set_tints entity_set_workshop_lights',
        off = 'entity_set_workshop_wall entity_set_wallpaper_07 entity_set_wallpaper_09 entity_set_wallpaper_03 entity_set_wallpaper_01 entity_set_wallpaper_02 entity_set_wallpaper_05 entity_set_wallpaper_06 entity_set_wallpaper_04 entity_set_art_2 entity_set_art_3 entity_set_art_3_nomod entity_set_art_1_nomod entity_set_art_2_nomod',
    },
    ['sf_dlc_office_sec'] = {
        on = 'entity_set_armoury entity_set_standard_office entity_set_wpaper_8 entity_set_tint_ag entity_set_spare_seats entity_set_player_seats entity_set_player_desk entity_set_m_golf_intro entity_set_m_setup entity_set_m_nightclub entity_set_m_yacht entity_set_m_promoter entity_set_m_limo_photo entity_set_m_limo_wallet entity_set_m_the_way entity_set_m_billionaire entity_set_m_families entity_set_m_ballas entity_set_m_hood entity_set_m_fire_booth entity_set_m_50 entity_set_m_taxi entity_set_m_gone_golfing entity_set_m_motel entity_set_m_construction entity_set_m_hit_list entity_set_m_tuner entity_set_m_attack entity_set_m_vehicles entity_set_m_trip_01 entity_set_m_trip_02 entity_set_m_trip_03 entity_set_disc_01 entity_set_disc_02 entity_set_disc_03 entity_set_disc_04 entity_set_disc_05 entity_set_disc_06 entity_set_art_1',
        off = 'entity_set_blocker entity_set_wpaper_7 entity_set_wpaper_9 entity_set_wpaper_3 entity_set_wpaper_1 entity_set_wpaper_2 entity_set_wpaper_5 entity_set_wpaper_6 entity_set_wpaper_4 entity_set_moving entity_set_art_2 entity_set_art_3',
    },
    ['sf_dlc_studio_sec'] = {
        on = 'entity_set_default',
        off = 'entity_set_island_pos2 entity_set_fix_stu_ext_p3a1 entity_set_fix_trip1_int_p2 entity_set_fix_stu_ext_p1 entity_set_fire',
    },
    ['sm_smugdlc_int_01'] = {
        on = 'set_floor_2 set_floor_decal_1 set_tint_shell set_office_modern set_bedroom_modern set_modarea set_bedroom_blinds_open set_bedroom_tint set_bedroom_clutter set_crane_tint set_lighting_hangar_c set_lighting_wall_neutral set_lighting_tint_props',
        off = 'set_floor_decal_2 set_floor_decal_3 set_floor_decal_4 set_floor_decal_5 set_floor_decal_6 set_floor_decal_7 set_floor_decal_8 set_floor_decal_9 set_floor_1 set_office_basic set_office_traditional set_bedroom_traditional set_bedroom_blinds_closed set_lighting_wall_tint02 set_lighting_wall_tint01 set_lighting_hangar_b set_lighting_hangar_a set_lighting_wall_tint03 set_lighting_wall_tint04 set_lighting_wall_tint05 set_lighting_wall_tint06 set_lighting_wall_tint07 set_lighting_wall_tint08 set_lighting_wall_tint09',
        tint = { set_floor_decal_1 = 1, set_tint_shell = 1, set_bedroom_tint = 1, set_crane_tint = 1, set_modarea = 1, set_lighting_tint_props = 1 },
    },
    ['tr_tuner_car_meet'] = {
        on = 'entity_set_time_trial entity_set_player entity_set_meet_crew entity_set_test_crew entity_set_meet_lights entity_set_test_lights',
        off = 'entity_set_meet_lights_cheap entity_set_test_lights_cheap',
    },
    ['tr_tuner_methlab_1'] = {
        on = 'tintable_walls',
        off = '',
        tint = { tintable_walls = 3 },
    },
    ['tr_tuner_mod_garage'] = {
        on = 'entity_set_style_9 entity_set_bedroom entity_set_table entity_set_chalkboard entity_set_cabinets entity_set_tints entity_set_laptop entity_set_lightbox entity_set_car_lift_default entity_set_car_lift_purchase',
        off = 'entity_set_box_clutter entity_set_style_1 entity_set_style_2 entity_set_style_3 entity_set_car_lift_cutscene entity_set_cut_seats entity_set_style_4 entity_set_style_5 entity_set_style_6 entity_set_style_7 entity_set_style_8 entity_set_bedroom_empty entity_set_virus entity_set_scope entity_set_thermal entity_set_jammers entity_set_container entity_set_train entity_set_iaa entity_set_methlab entity_set_bombs entity_set_ecu entity_set_plate entity_set_drive entity_set_def_table',
    },
    ['v_apart_midspaz'] = {
        on = '',
        off = 'apart_mid_strip_c apart_mid_strip_b apart_mid_strip_a apart_mid_booze_a apart_mid_booze_b apart_mid_booze_c apart_mid_smoke_a apart_mid_smoke_b apart_mid_smoke_c',
    },
    ['v_apartment_high'] = {
        on = '',
        off = 'apart_hi_booze_a apart_hi_booze_b apart_hi_booze_c apart_hi_smokes_a apart_hi_smokes_b apart_hi_smokes_c apart_hi_strip_a apart_hi_strip_b apart_hi_strip_c',
    },
    ['v_fib02'] = {
        on = '',
        off = 'v_fib02_set_ah3b v_fib02_set_ah3a',
    },
    ['v_fib03'] = {
        on = 'v_fib03_door_light',
        off = 'v_fib03_set_ah3a v_fib03_set_ah3b',
    },
    ['v_fib04'] = {
        on = '',
        off = 'v_fib04_set_ah3a',
    },
    ['v_franklins'] = {
        on = 'v_57_franklinstuff',
        off = 'v_57_franklin_left v_57_gangbandana v_57_safari',
    },
    ['v_franklinshouse'] = {
        on = 'franklin_settled unlocked',
        off = 'showhome_only bong_and_wine locked franklin_unpacking progress_tux progress_flyer progress_tshirt',
    },
    ['v_hanger'] = {
        on = '',
        off = 'hanger_blood_splat',
    },
    ['v_michael'] = {
        on = 'v_michael_d_items v_michael_m_items v_michael_s_items v_michael_l_items v_michael_bed_tidy',
        off = 'v_michael_m_items_swap v_michael_s_items_swap burgershot_yoga michael_premier v_michael_d_moved v_michael_m_moved v_michael_l_moved v_michael_jewelheist v_michael_fameshame v_michael_plane_ticket v_michael_bed_messy v_michael_book',
    },
    ['v_michael_garage'] = {
        on = '',
        off = 'v_michael_scuba',
    },
    ['v_mp_apt_h_01'] = {
        on = '',
        off = 'apart_hi_booze_b apart_hi_strip_b apart_hi_smokes_b apart_hi_booze_a apart_hi_smokes_c apart_hi_strip_a apart_hi_smokes_a apart_hi_booze_c apart_hi_strip_c',
    },
    ['v_studio_lo'] = {
        on = '',
        off = 'studio_lo_strip_c studio_lo_strip_b studio_lo_strip_a studio_lo_booze_a studio_lo_booze_c studio_lo_booze_b studio_lo_smoke_a studio_lo_smoke_b studio_lo_smoke_c',
    },
    ['v_sweat'] = {
        on = '',
        off = 'jewel_gasmasks v_35_fireman v_35_kitbag v_35_body_armour v_35_bigscore_prints v_53_agency_blueprint v_53_agency_overalls',
    },
    ['v_trailer'] = {
        on = '',
        off = 'v_26_michael_stay1 v_26_trevor_helmet1 v_24_trevor_briefcase1',
    },
    ['v_trailertidy'] = {
        on = '',
        off = 'v_26_michael_stay2 v_26_trevor_helmet2 v_24_trevor_briefcase2',
    },
    ['v_trailertrash'] = {
        on = '',
        off = 'v_26_michael_stay3 v_26_trevor_helmet3 v_24_trevor_briefcase3',
    },
    ['v_trevors'] = {
        on = 'swap_clean_apt swap_sofa_a swap_mrjam_a',
        off = 'layer_debra_pic layer_wade_shit layer_whiskey layer_mess_a layer_mess_b layer_mess_c layer_torture swap_sofa_b swap_mrjam_c swap_mrjam_b swap_wade_sofa_a swap_sofa_c layer_sextoys_a',
    },
    ['vw_dlc_casino_apart'] = {
        on = 'set_pent_tint_shell set_pent_pattern_01 set_pent_media_bar_open set_pent_spa_bar_open set_pent_dealer set_pent_arcade_modern set_pent_clutter_02 set_pent_bar_clutter set_pent_bar_light_0',
        off = 'set_pent_nodealer set_pent_media_bar_closed set_pent_spa_bar_closed set_pent_pattern_02 set_pent_pattern_03 set_pent_pattern_04 set_pent_pattern_05 set_pent_pattern_06 set_pent_pattern_07 set_pent_pattern_08 set_pent_pattern_09 set_pent_arcade_retro set_pent_clutter_03 set_pent_clutter_01 set_pent_lounge_blocker set_pent_guest_blocker set_pent_office_blocker set_pent_cine_blocker set_pent_spa_blocker set_pent_bar_blocker set_pent_bar_party_after set_pent_bar_party_2 set_pent_bar_light_01 set_pent_bar_light_02 set_pent_bar_party_0 set_pent_bar_party_1',
        tint = { set_pent_tint_shell = 1, set_pent_pattern_01 = 1 },
    },
    ['vw_dlc_casino_main'] = {
        on = 'casino_manager_default',
        off = 'casino_manager_workout',
    },
    ['xm3_dlc_int_01_xm3'] = {
        on = 'set_equipment_upgrade set_product_01 set_product_02 set_product_03 set_product_04 set_product_05 set_supplies_02 set_supplies_03 set_supplies_04 set_supplies_01 set_supplies_05',
        off = '',
    },
    ['xm3_dlc_int_02_xm3'] = {
        on = 'entity_set_shell_03 entity_set_tint_01 entity_set_numbers_01',
        off = 'entity_set_shell_01 entity_set_shell_02 entity_set_numbers_02 entity_set_numbers_03 entity_set_numbers_04 entity_set_numbers_05',
        tint = { entity_set_tint_01 = 1 },
    },
    ['xm3_dlc_int_03_xm3'] = {
        on = 'entity_set_roller_door_closed entity_set_freemode_1 entity_set_freemode_2 entity_set_freemode_3 entity_set_freemode_4 entity_set_freemode_5 entity_set_freemode_6 entity_set_freemode_7 entity_set_freemode_8 entity_set_freemode_9 entity_set_freemode_10 entity_set_freemode_11',
        off = 'entity_set_mission_3 entity_set_mission_6 entity_set_mission_8 entity_set_mission_9 entity_set_mission_11 entity_set_mission_2 entity_set_roller_door_open',
    },
    ['xm_x17dlc_int_01'] = {
        on = 'control_1 control_2 control_3 weapons_mod vehicle_mod shell_tint',
        off = 'gold_bling',
        tint = { shell_tint = 1 },
    },
    ['xm_x17dlc_int_02'] = {
        on = 'set_int_02_shell set_int_02_cannon set_int_02_security set_int_02_sleep set_int_02_sleep3 set_int_02_lounge3 set_int_02_decal_01 set_int_02_clutter1 set_int_02_crewemblem set_int_02_trophy1 set_int_02_trophy_sub set_int_02_trophy_iaa',
        off = 'set_int_02_decal_02 set_int_02_decal_03 set_int_02_decal_04 set_int_02_decal_05 set_int_02_decal_06 set_int_02_decal_07 set_int_02_decal_08 set_int_02_decal_09 set_int_02_lounge2 set_int_02_no_cannon set_int_02_lounge1 set_int_02_sleep2 set_int_02_no_security set_int_02_no_sleep set_int_02_parts_avenger1 set_int_02_parts_avenger2 set_int_02_parts_avenger3 set_int_02_parts_cheno2 set_int_02_parts_cheno1 set_int_02_parts_cheno3 set_int_02_parts_panther1 set_int_02_parts_panther2 set_int_02_parts_panther3 set_int_02_parts_riot2 set_int_02_parts_riot3 set_int_02_parts_riot1 set_int_02_parts_thruster3 set_int_02_parts_thruster1 set_int_02_parts_thruster2 set_int_02_clutter2 set_int_02_clutter3 set_int_02_clutter4 set_int_02_clutter5 set_int_02_paramedic_complete set_int_02_forcedentry_complete set_int_02_aqualungs_complete set_int_02_daylightrob_complete set_int_02_burglary_complete set_int_02_flightrecord_complete set_int_02_outfit_paramedic set_int_02_outfit_morgue set_int_02_outfit_serverfarm set_int_02_outfit_iaa set_int_02_outfit_steal_avenger set_int_02_outfit_foundry set_int_02_outfit_riot_van set_int_02_outfit_stromberg set_int_02_outfit_sub_finale set_int_02_outfit_predator set_int_02_outfit_khanjali set_int_02_outfit_volatol',
        tint = { set_int_02_shell = 1, set_int_02_cannon = 1, set_int_02_security = 1, set_int_02_sleep = 1, set_int_02_sleep3 = 1, set_int_02_lounge3 = 1, set_int_02_trophy_sub = 1, set_int_02_decal_01 = 1 },
    },
    ['xm_x17dlc_int_facility'] = {
        on = 'iaa_conf2_chairs iaa_benches',
        off = 'iaa_coverpoints_01',
    },
    ['xs_arena_vip'] = {
        on = '',
        off = 'vip_xmas_decs',
    },
    ['xs_x18_int_01'] = {
        on = 'set_dystopian_scene set_dystopian_04 set_wall_no_pit set_team_band_a set_team_band_b set_team_band_d set_team_band_c set_lights_evening set_crowd_b set_crowd_d set_crowd_c set_crowd_a',
        off = 'set_pit_high set_pit_low set_pit_mid set_pit_fence_closed set_pit_fence_demolition set_pit_fence_oval set_turrets set_scifi_02 set_scifi_03 set_scifi_04 set_scifi_05 set_scifi_06 set_scifi_07 set_scifi_08 set_scifi_09 set_scifi_10 set_dystopian_09 set_animation_seats set_dystopian_07 set_dystopian_03 set_dystopian_05 set_dystopian_01 set_dystopian_02 set_dystopian_10 set_dystopian_12 set_dystopian_17 set_pit_fence_ovala set_pit_fence_ovalb set_lights_midday set_lights_hell set_lights_night set_lights_sandstorm set_lights_saccharine set_lights_morning set_lights_storm set_lights_toxic set_scifi_01 set_wasteland_scene set_scifi_scene set_pit_fence_wall set_centreline_scifi_05 set_centreline_wasteland_05 set_centreline_dystopian_05 set_lights_atlantis set_turrets_wasteland set_turrets_scifi set_dystopian_06 set_dystopian_08 set_lights_sfnight set_wasteland_03 set_wasteland_09 set_wasteland_04 set_wasteland_05 set_wasteland_06 set_wasteland_07 set_wasteland_08 set_wasteland_10 set_wasteland_02 set_wasteland_01',
    },
    ['xs_x18_int_mod'] = {
        on = 'set_int_mod_shell_def set_int_mod_booth_combo set_int_mod_trophy_career set_int_mod_trophy_score set_int_mod_trophy_time_served set_int_mod_trophy_got_one set_int_mod_trophy_outta_here set_int_mod_trophy_shunt set_int_mod_trophy_bobby set_int_mod_trophy_killed set_int_mod_trophy_crowd set_int_mod_trophy_duck set_int_mod_trophy_bandito set_int_mod_trophy_spinner set_int_mod_trophy_lens set_int_mod_trophy_war set_int_mod_trophy_unstoppable set_int_mod_trophy_contact set_int_mod_trophy_tower set_int_mod_trophy_step set_int_mod_trophy_pegasus set_int_mod_trophy_wageworker set_mod1_style_01 set_arena_no_peds set_office_hitech set_office_trinket_01 set_office_trinket_02 set_office_trinket_03 set_office_trinket_04 set_office_trinket_06 set_office_trinket_07 set_bench_clutter set_bandito_rc',
        off = 'set_int_mod_booth_def set_int_mod_booth_ben set_int_mod_booth_wp set_mod1_style_09 set_mod1_style_07 set_mod1_style_04 set_mod1_style_03 set_mod1_style_02 set_mod1_style_08 set_arena_peds set_xmas_decorations set_int_mod_construction_01 set_int_mod_construction_02 set_int_mod_construction_03 set_int_mod_bedroom_blocker set_office_industrial set_office_standard set_mod1_style_05 set_mod1_style_06',
    },
    ['xs_x18_int_mod2'] = {
        on = 'set_int_mod2_b1 set_mod2_style_01 set_int_mod2_b_tint',
        off = 'set_int_mod2_b2 set_mod2_style_02 set_mod2_style_03 set_mod2_style_04 set_mod2_style_05 set_mod2_style_06 set_mod2_style_07 set_mod2_style_08 set_mod2_style_09',
    },
    ['imp_dt1_02_cargarage_b'] = {
        on = 'garage_decor_04 lighting_option01 numbering_style01_n2',
        off = 'garage_decor_01 garage_decor_02 garage_decor_03 lighting_option02 lighting_option03 lighting_option04 lighting_option05 lighting_option06 lighting_option07 lighting_option08 lighting_option09 numbering_style01_n1 numbering_style02_n1 numbering_style03_n1 numbering_style04_n1 numbering_style05_n1 numbering_style06_n1 numbering_style07_n1 numbering_style08_n1 numbering_style09_n1 numbering_style05_n2 numbering_style02_n2 numbering_style03_n2 numbering_style04_n2 numbering_style09_n2 numbering_style06_n2 numbering_style07_n2 numbering_style08_n2 numbering_style05_n3 numbering_style02_n3 numbering_style03_n3 numbering_style04_n3 numbering_style09_n3 numbering_style06_n3 numbering_style07_n3 numbering_style08_n3 numbering_style01_n3',
    },
    ['imp_dt1_02_cargarage_c'] = {
        on = 'garage_decor_04 lighting_option01 numbering_style01_n3',
        off = 'garage_decor_01 garage_decor_02 garage_decor_03 lighting_option02 lighting_option03 lighting_option04 lighting_option05 lighting_option06 lighting_option07 lighting_option08 lighting_option09 numbering_style01_n1 numbering_style02_n1 numbering_style03_n1 numbering_style04_n1 numbering_style05_n1 numbering_style06_n1 numbering_style07_n1 numbering_style08_n1 numbering_style09_n1 numbering_style05_n2 numbering_style02_n2 numbering_style03_n2 numbering_style04_n2 numbering_style09_n2 numbering_style06_n2 numbering_style07_n2 numbering_style08_n2 numbering_style01_n2 numbering_style05_n3 numbering_style02_n3 numbering_style03_n3 numbering_style04_n3 numbering_style09_n3 numbering_style06_n3 numbering_style07_n3 numbering_style08_n3',
    },
    ['imp_dt1_11_cargarage_b'] = {
        on = 'garage_decor_04 lighting_option01 numbering_style01_n2',
        off = 'garage_decor_01 garage_decor_02 garage_decor_03 lighting_option02 lighting_option03 lighting_option04 lighting_option05 lighting_option06 lighting_option07 lighting_option08 lighting_option09 numbering_style01_n1 numbering_style02_n1 numbering_style03_n1 numbering_style04_n1 numbering_style05_n1 numbering_style06_n1 numbering_style07_n1 numbering_style08_n1 numbering_style09_n1 numbering_style05_n2 numbering_style02_n2 numbering_style03_n2 numbering_style04_n2 numbering_style09_n2 numbering_style06_n2 numbering_style07_n2 numbering_style08_n2 numbering_style05_n3 numbering_style02_n3 numbering_style03_n3 numbering_style04_n3 numbering_style09_n3 numbering_style06_n3 numbering_style07_n3 numbering_style08_n3 numbering_style01_n3',
    },
    ['imp_dt1_11_cargarage_c'] = {
        on = 'garage_decor_04 lighting_option01 numbering_style01_n3',
        off = 'garage_decor_01 garage_decor_02 garage_decor_03 lighting_option02 lighting_option03 lighting_option04 lighting_option05 lighting_option06 lighting_option07 lighting_option08 lighting_option09 numbering_style01_n1 numbering_style02_n1 numbering_style03_n1 numbering_style04_n1 numbering_style05_n1 numbering_style06_n1 numbering_style07_n1 numbering_style08_n1 numbering_style09_n1 numbering_style05_n2 numbering_style02_n2 numbering_style03_n2 numbering_style04_n2 numbering_style09_n2 numbering_style06_n2 numbering_style07_n2 numbering_style08_n2 numbering_style01_n2 numbering_style05_n3 numbering_style02_n3 numbering_style03_n3 numbering_style04_n3 numbering_style09_n3 numbering_style06_n3 numbering_style07_n3 numbering_style08_n3',
    },
    ['imp_sm_13_cargarage_b'] = {
        on = 'garage_decor_04 lighting_option01 numbering_style01_n2',
        off = 'garage_decor_01 garage_decor_02 garage_decor_03 lighting_option02 lighting_option03 lighting_option04 lighting_option05 lighting_option06 lighting_option07 lighting_option08 lighting_option09 numbering_style01_n1 numbering_style02_n1 numbering_style03_n1 numbering_style04_n1 numbering_style05_n1 numbering_style06_n1 numbering_style07_n1 numbering_style08_n1 numbering_style09_n1 numbering_style05_n2 numbering_style02_n2 numbering_style03_n2 numbering_style04_n2 numbering_style09_n2 numbering_style06_n2 numbering_style07_n2 numbering_style08_n2 numbering_style05_n3 numbering_style02_n3 numbering_style03_n3 numbering_style04_n3 numbering_style09_n3 numbering_style06_n3 numbering_style07_n3 numbering_style08_n3 numbering_style01_n3',
    },
    ['imp_sm_13_cargarage_c'] = {
        on = 'garage_decor_04 lighting_option01 numbering_style01_n3',
        off = 'garage_decor_01 garage_decor_02 garage_decor_03 lighting_option02 lighting_option03 lighting_option04 lighting_option05 lighting_option06 lighting_option07 lighting_option08 lighting_option09 numbering_style01_n1 numbering_style02_n1 numbering_style03_n1 numbering_style04_n1 numbering_style05_n1 numbering_style06_n1 numbering_style07_n1 numbering_style08_n1 numbering_style09_n1 numbering_style05_n2 numbering_style02_n2 numbering_style03_n2 numbering_style04_n2 numbering_style09_n2 numbering_style06_n2 numbering_style07_n2 numbering_style08_n2 numbering_style01_n2 numbering_style05_n3 numbering_style02_n3 numbering_style03_n3 numbering_style04_n3 numbering_style09_n3 numbering_style06_n3 numbering_style07_n3 numbering_style08_n3',
    },
    ['imp_sm_15_cargarage_b'] = {
        on = 'garage_decor_04 lighting_option01 numbering_style01_n2',
        off = 'garage_decor_01 garage_decor_02 garage_decor_03 lighting_option02 lighting_option03 lighting_option04 lighting_option05 lighting_option06 lighting_option07 lighting_option08 lighting_option09 numbering_style01_n1 numbering_style02_n1 numbering_style03_n1 numbering_style04_n1 numbering_style05_n1 numbering_style06_n1 numbering_style07_n1 numbering_style08_n1 numbering_style09_n1 numbering_style05_n2 numbering_style02_n2 numbering_style03_n2 numbering_style04_n2 numbering_style09_n2 numbering_style06_n2 numbering_style07_n2 numbering_style08_n2 numbering_style05_n3 numbering_style02_n3 numbering_style03_n3 numbering_style04_n3 numbering_style09_n3 numbering_style06_n3 numbering_style07_n3 numbering_style08_n3 numbering_style01_n3',
    },
    ['imp_sm_15_cargarage_c'] = {
        on = 'garage_decor_04 lighting_option01 numbering_style01_n3',
        off = 'garage_decor_01 garage_decor_02 garage_decor_03 lighting_option02 lighting_option03 lighting_option04 lighting_option05 lighting_option06 lighting_option07 lighting_option08 lighting_option09 numbering_style01_n1 numbering_style02_n1 numbering_style03_n1 numbering_style04_n1 numbering_style05_n1 numbering_style06_n1 numbering_style07_n1 numbering_style08_n1 numbering_style09_n1 numbering_style05_n2 numbering_style02_n2 numbering_style03_n2 numbering_style04_n2 numbering_style09_n2 numbering_style06_n2 numbering_style07_n2 numbering_style08_n2 numbering_style01_n2 numbering_style05_n3 numbering_style02_n3 numbering_style03_n3 numbering_style04_n3 numbering_style09_n3 numbering_style06_n3 numbering_style07_n3 numbering_style08_n3',
    },
}
