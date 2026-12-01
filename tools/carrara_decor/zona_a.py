# Decorul POI-ului A pe Track23 (Carrara), citit de tools/gen_carrara_route.py.
# Un fisier per POI ca constructorii din gauntlet sa lucreze in paralel fara conflicte
# (docs/track_briefs/carrara_poi_gauntlet.md). Generatorul ramane sursa de adevar: Track23.tscn
# se regenereaza, nu se editeaza de mana.
#
# ITEMS: (nume, glb, frac pe INDEX, lateral, yaw[, optiuni])
#   nume     unic pe TOATA pista, prefixat cu litera zonei ("A_...")
#   glb      relativ la res://assets/models/carrara/ sau cale res:// completa (reuse din alte kituri)
#   lateral  metri la DREAPTA sensului de cursa (negativ = stanga), fata de axa drumului
#   yaw      grade, relativ la directia drumului (-Z al piesei spre inainte la 0)
#   optiuni  dict, toate optionale: "along" (m inainte), "scale" (uniform), "tilt" (urmeaza panta
#            drumului in lung), "coliziune" ("hull" implicit / "mesh" / "trunk" / "none"), "y" (cota
#            absoluta, altfel KIT_Y sau cota drumului - 0.3)
# KIT_Y: cotele MASURATE (terenul minim de sub amprenta - 3 cm), din
#   `ProbeCarraraMontaj.tscn -- --decor`. O piesa fara cota masurata sta la cota drumului - 0.3.
#
# RUNDA "grila" (decizia dezvoltatorului, 31 oct 2026): decorul are voie LANGA grila de start si pe
# dreapta (baltile sunt oricum la 250-300 m, in ceata). Valul 1 iesise pe (c) cu "curtea goala, totul
# intr-un rand departat": pe un platou plat de ~80 m, cu prim-planul si dreapta tinute libere, orice
# cantitate de decor ramanea mica pe atata bej. Acum curtea se intinde pe TOT drumul vazut de la grila
# (x -170 .. -60, adica `along` -22 .. +88 fata de linia de start, frac 0), pe trei planuri:
#   1. marginea curtii, la 4-6 m de asfalt pe stanga (gramezi si utilaje solide, convexe, cu goluri de
#      cel putin o masina intre ele: nicio buzunar in care sa se intepeneasca plutonul);
#   2. curtea propriu-zisa la 13-25 m (turnul, magazia, excavatorul, muzeul, biroul pe doua niveluri);
#   3. depozitul de blocuri mari la 28-34 m, care inchide orizontul gol din stanga ca peretele carierei
#      din bara.
# Pe dreapta, cordonul de blocuri pe banca dintre berma din cod (lat 5,3-7,4) si buza: FANTOME
# (`coliziune: none`), fiindca dincolo de berma o piesa solida face buzunarul care a prins o masina pe
# ProbeRace in valul 1 (A_R2a, s14).
# Pozitiile in lung sunt `along` fata de linia de start (frac 0, x -148): drumul e drept de la tunel
# (x -199) pana la iesirea coridorului (x -27), deci un `along` negativ cade pe grila, nu pe alt tronson.

_F0 = 0.0  # linia de start

ITEMS = [
    # ---- 1. langa grila, la piciorul falezei portalului Marmifera: cisternele albastre (bara: langa portal)
    ('A_CisternaA', 'props/water_tank.glb', _F0, -14.5, 0.0, {'along': -18.0}),
    ('A_CisternaB', 'props/water_tank.glb', _F0, -17.4, 0.0, {'along': -16.6}),
    ('A_RezervorG', 'props/fuel_tank.glb', _F0, -16.0, 90.0, {'along': -12.6}),
    # Gramada de la linia de start, pe marginea curtii (fata dinspre drum la ~8,7 m de ax).
    ('A_G1a', 'rocks/block_stack_b.glb', _F0, -10.6, 4.0, {'along': -1.5, 'scale': 1.2}),
    ('A_G1b', 'rocks/marble_block_b.glb', _F0, -10.1, 12.0, {'along': 1.9}),
    ('A_G1c', 'rocks/marble_block_a.glb', _F0, -12.6, -20.0, {'along': 2.4}),
    ('A_G0', 'rocks/marble_block_c.glb', _F0, -10.0, 88.0, {'along': -22.0}),
    # ---- 2. containerul-birou de la linia de start (valul 1).
    ('A_Container', 'buildings/office_container.glb', _F0, -16.0, 90.0, {'along': 8.0}),
    ('A_Tambur', 'props/cable_reel.glb', _F0, -12.4, 30.0, {'along': 12.6}),
    ('A_Semn', 'props/quarry_sign_b.glb', _F0, -8.6, -90.0, {'along': 4.6}),
    # Excavatorul de decor (copia statica a hazardului, fara script) incarca un bloc de pe marginea curtii.
    ('A_ExcavatorDecor', 'vehicles/quarry_excavator.glb', _F0, -15.5, -55.0, {'along': 19.0}),
    ('A_ExcBloc', 'rocks/marble_block_b.glb', _F0, -10.2, 18.0, {'along': 23.4}),
    # Turnul de piatra patrat al curtii, in spatele muzeului (reperul inalt din mijlocul cadrului de la
    # 0.01). Inlocuitor: stiva de trei blocuri la 2,2x (5,1 x 7,9 x 4,7 m), piatra crem pe paleta.
    # `colonnata_house_b` a fost incercata intai: acoperisul rosu si zidaria gri-albastra (casa nu are
    # inca maparea de clase pe Carrara) ieseau din paleta barei.
    # Integrare: turnul de piatra din kit (stone_tower.glb, corp 3,6 x 3,6 m, 8,1 m pana la parapet; grinda
    # scripetelui pe +X, spre drum la yaw 0 -> 90 o intoarce in lung).
    ('A_Turn', 'buildings/stone_tower.glb', _F0, -21.5, 2.0, {'along': 33.0}),
    # Mijlocul curtii (13-25 m) intre utilaje: moloz si blocuri informe, ca bara sa nu aiba pete goale.
    ('A_Moloz1', 'rocks/rubble_pile_a.glb', _F0, -21.0, 30.0, {'along': 47.0}),
    ('A_Informe1', 'rocks/block_informe_a.glb', _F0, -21.5, 40.0, {'along': 24.0, 'scale': 1.3}),
    ('A_Informe2', 'rocks/block_informe_b.glb', _F0, -24.0, -15.0, {'along': 2.0, 'scale': 1.2}),
    # ---- nucleul de la 0.019 (valul 1, ce a ramas): rezervorul, forajul, gramada P1 (fara spatele ei, care
    # acoperea magazia) si coada lui P2. Pozitiile sunt fata de NF = 0.019 (x -108,7).
    ('A_Rezervor', 'props/fuel_tank.glb', 0.019, -25.8, 90.0, {'along': 15.5}),
    ('A_Foreza', 'vehicles/drill_rig.glb', 0.019, -20.2, 20.0, {'along': 16.0}),
    ('A_P1a', 'rocks/block_stack_b.glb', 0.019, -12.0, 3.0, {'along': 0.5, 'scale': 1.6}),
    ('A_P1b', 'rocks/block_stack_a.glb', 0.019, -12.2, -5.0, {'along': 4.2, 'scale': 1.5}),
    ('A_P1f', 'rocks/rubble_pile_b.glb', 0.019, -14.6, 0.0, {'along': 6.8}),
    ('A_P1g', 'rocks/block_informe_b.glb', 0.019, -10.9, -20.0, {'along': 6.9}),
    ('A_P2f', 'rocks/rubble_pile_a.glb', 0.019, -16.0, 0.0, {'along': 16.0}),
    ('A_P2g', 'rocks/block_informe_a.glb', 0.019, -11.2, 15.0, {'along': 25.6}),
    # Runda 2 (criticul orb r1: "blocurile stau intr-un singur zid continuu pe stanga, strada cu lazi, nu
    # curte"; lipsesc magazia, cisternele, verdele): gramada P2 si spatele lui P1 au disparut, biroul pe doua
    # niveluri la fel (prea multe containere), iar IN FATA gramezii P1 sta magazia cu acoperis de tabla si
    # cisternele albastre, cu turnul deasupra lor, in cadrul de la 0.01. Muzeul s-a mutat pe dreapta (ca in bara).
    # Magazia: doua containere lipite pe lung (6 x 5,2 m).
    # Integrare: magazia din kit (tin_shed.glb, corp 6,0 x 4,4 m, coama 3,64 m, sopronul lipit pe +X).
    ('A_Sopron', 'buildings/tin_shed.glb', _F0, -15.6, 90.0, {'along': 28.0}),
    ('A_CisternaC', 'props/water_tank.glb', _F0, -12.6, 0.0, {'along': 35.4}),
    ('A_CisternaD', 'props/water_tank.glb', _F0, -15.5, 0.0, {'along': 36.2}),
    # Verdele curtii: castani intre turn si birou si dupa magazie, ginestra la piciorul turnului.
    # Integrare: castanul (chestnut_tree_a/b.glb) si ginestra infloritoare (ginestra_fiorita.glb) din kit.
    ('A_Castan4', 'plants/chestnut_tree_b.glb', _F0, -27.5, 50.0, {'along': 40.5, 'coliziune': 'trunk'}),
    ('A_Castan5', 'plants/chestnut_tree_a.glb', _F0, -20.0, 160.0, {'along': 72.0, 'coliziune': 'trunk'}),
    ('A_Castan6', 'plants/chestnut_tree_a.glb', _F0, -22.0, -70.0, {'along': 1.0, 'coliziune': 'trunk'}),
    ('A_Ginestra6', 'plants/ginestra_fiorita.glb', _F0, -19.0, 20.0, {'along': 38.0, 'scale': 1.3}),
    ('A_Ginestra7', 'plants/ginestra_fiorita.glb', _F0, -25.6, 120.0, {'along': 36.5, 'scale': 1.3}),
    # Dreapta: doi castani pe POLITA de sub buza (+20,2, treptele lui B; buza e la lat +12,5): doar coroana
    # trece de buza, ca A_Castan1-3. Fantome.
    ('A_Castan7', 'plants/chestnut_tree_b.glb', _F0, 14.5, 10.0, {'along': 19.0, 'coliziune': 'none'}),
    ('A_Castan8', 'plants/chestnut_tree_a.glb', _F0, 15.5, 200.0, {'along': 37.0, 'coliziune': 'none'}),
    # ---- 3. depozitul de blocuri mari (28-34 m): inchide orizontul gol din stanga, ca peretele din bara.
    ('A_D1', 'rocks/block_stack_b.glb', _F0, -30.0, 5.0, {'along': -10.0, 'scale': 2.0}),
    ('A_D2', 'rocks/marble_block_c.glb', _F0, -31.5, 86.0, {'along': -3.0, 'scale': 2.0}),
    ('A_D3', 'rocks/block_stack_a.glb', _F0, -29.0, -8.0, {'along': 5.0, 'scale': 2.0}),
    ('A_D4', 'rocks/block_stack_b.glb', _F0, -33.0, 12.0, {'along': 11.0, 'scale': 1.8}),
    ('A_D5', 'rocks/marble_block_c.glb', _F0, -30.0, 2.0, {'along': 19.0, 'scale': 1.8}),
    ('A_D6', 'rocks/block_stack_b.glb', _F0, -31.0, -4.0, {'along': 27.0, 'scale': 2.2}),
    ('A_D7', 'rocks/block_stack_a.glb', _F0, -28.5, 6.0, {'along': 34.0, 'scale': 1.8}),
    ('A_D8c', 'rocks/block_stack_a.glb', _F0, -33.5, 8.0, {'along': 60.0, 'scale': 2.0}),
    ('A_D9', 'rocks/block_stack_b.glb', _F0, -30.0, 3.0, {'along': 70.0, 'scale': 2.0}),
    ('A_D10', 'rocks/block_stack_a.glb', _F0, -33.0, -6.0, {'along': 77.0, 'scale': 2.0}),
    # ---- 4. Runda 3 (criticul orb r2: "nimic nu inchide curtea: recuzita pe o campie plata, cu golul cetii
    # in spate; in bara curtea e o terasa taiata in marmura, cu peretele crem in trepte"). Peretele carierei
    # din blocuri uriase pe stanga, dupa depozit: treapta 1 la lat -40 (12 x 8 x 8 m, fata la -36), treapta 2
    # la lat -50 (16,5 x 11 m), deci un perete in doua trepte, 8 si 11 m. Marmura e triplanara de lume
    # (`carrara_marble`), deci scala nu intinde dungile. Se opreste inainte de iesirea camionului 1 (x > -50).
    ('A_Perete1_0', 'rocks/marble_block_c.glb', _F0, -40.0, 91.5, {'along': -14.0, 'scale': 4.0}),
    ('A_Perete1_1', 'rocks/marble_block_c.glb', _F0, -40.0, 88.0, {'along': -2.0, 'scale': 3.6}),
    ('A_Perete1_2', 'rocks/marble_block_c.glb', _F0, -40.0, 90.5, {'along': 10.0, 'scale': 4.3}),
    ('A_Perete1_3', 'rocks/marble_block_c.glb', _F0, -40.0, 92.5, {'along': 22.0, 'scale': 3.8}),
    ('A_Perete1_4', 'rocks/marble_block_c.glb', _F0, -40.0, 89.0, {'along': 34.0, 'scale': 4.1}),
    ('A_Perete1_5', 'rocks/marble_block_c.glb', _F0, -40.0, 91.0, {'along': 46.0, 'scale': 3.7}),
    ('A_Perete1_6', 'rocks/marble_block_c.glb', _F0, -40.0, 87.5, {'along': 58.0, 'scale': 4.2}),
    ('A_Perete1_7', 'rocks/marble_block_c.glb', _F0, -40.0, 90.0, {'along': 70.0, 'scale': 3.9}),
    ('A_Perete1_8', 'rocks/marble_block_c.glb', _F0, -40.0, 92.0, {'along': 82.0, 'scale': 4.0}),
    ('A_Perete2_0', 'rocks/marble_block_c.glb', _F0, -50.5, 88.5, {'along': -8.0, 'scale': 5.5}),
    ('A_Perete2_1', 'rocks/marble_block_c.glb', _F0, -50.5, 92.0, {'along': 7.0, 'scale': 5.2}),
    ('A_Perete2_2', 'rocks/marble_block_c.glb', _F0, -50.5, 89.5, {'along': 22.0, 'scale': 5.5}),
    ('A_Perete2_3', 'rocks/marble_block_c.glb', _F0, -50.5, 87.5, {'along': 37.0, 'scale': 5.2}),
    ('A_Perete2_4', 'rocks/marble_block_c.glb', _F0, -50.5, 91.0, {'along': 52.0, 'scale': 5.5}),
    ('A_Perete2_5', 'rocks/marble_block_c.glb', _F0, -50.5, 89.0, {'along': 67.0, 'scale': 5.2}),
    ('A_Perete2_6', 'rocks/marble_block_c.glb', _F0, -50.5, 92.5, {'along': 82.0, 'scale': 5.5}),
    # Treapta 3 la lat -64 (21 x 14 m): peretele urca 8 -> 11 -> 14 m si umple banda de ceata din stanga.
    ('A_Perete3_0', 'rocks/marble_block_c.glb', _F0, -64.0, 92.0, {'along': -2.0, 'scale': 7.0}),
    ('A_Perete3_1', 'rocks/marble_block_c.glb', _F0, -64.0, 88.5, {'along': 19.0, 'scale': 6.6}),
    ('A_Perete3_2', 'rocks/marble_block_c.glb', _F0, -64.0, 91.0, {'along': 40.0, 'scale': 7.0}),
    ('A_Perete3_3', 'rocks/marble_block_c.glb', _F0, -64.0, 87.5, {'along': 61.0, 'scale': 6.6}),
    ('A_Perete3_4', 'rocks/marble_block_c.glb', _F0, -64.0, 90.5, {'along': 82.0, 'scale': 7.0}),
    # ---- Runda 4 (criticul orb r3: "benzi late de praf gol pe ambii umeri; in bara podeaua e plina de
    # blocuri mici, aschii si moloz"): cioburi si moloz marunt pe umeri si in curte. FANTOME: pe stanga nu e
    # berma, iar un cub de 0,75 m solid la 2-3 m de asfalt ar lansa o masina impinsa din pluton; sunt sub
    # 0,8 m, deci o roata care trece prin ele nu se citeste ca perete.
    ('A_CiobL1', 'rocks/marble_block_a.glb', _F0, -7.6, 20.0, {'coliziune': 'none', 'along': 11.0, 'scale': 0.5}),
    ('A_CiobL2', 'rocks/rubble_pile_b.glb', _F0, -9.2, 0.0, {'coliziune': 'none', 'along': 14.0, 'scale': 0.5}),
    ('A_CiobL3', 'rocks/block_informe_b.glb', _F0, -7.4, 50.0, {'coliziune': 'none', 'along': 17.0, 'scale': 0.5}),
    ('A_CiobL4', 'rocks/marble_block_b.glb', _F0, -8.2, -25.0, {'coliziune': 'none', 'along': 20.0, 'scale': 0.4}),
    ('A_CiobL5', 'rocks/rubble_pile_a.glb', _F0, -8.4, 70.0, {'coliziune': 'none', 'along': 27.0, 'scale': 0.45}),
    ('A_CiobL6', 'rocks/marble_block_a.glb', _F0, -7.6, 10.0, {'coliziune': 'none', 'along': 32.0, 'scale': 0.6}),
    # A_CiobL7 nu e ciob: block_informe_a la 0,5 iese 2,1 x 1,5 m (peste pragul de 0,8 m de mai sus), deci are
    # hull (dec 2026, „ce s-ar lovi realist pe margine").
    ('A_CiobL7', 'rocks/block_informe_a.glb', _F0, -8.0, -40.0, {'along': 49.0, 'scale': 0.5}),
    ('A_CiobL8', 'rocks/marble_block_a.glb', _F0, -9.5, 35.0, {'coliziune': 'none', 'along': 53.0, 'scale': 0.45}),
    ('A_CiobL9', 'rocks/rubble_pile_b.glb', _F0, -7.8, 120.0, {'coliziune': 'none', 'along': 58.0, 'scale': 0.5}),
    ('A_CiobL10', 'rocks/marble_block_b.glb', _F0, -8.2, 15.0, {'coliziune': 'none', 'along': 70.0, 'scale': 0.45}),
    ('A_CiobL11', 'rocks/rubble_pile_a.glb', _F0, -11.0, -60.0, {'coliziune': 'none', 'along': 13.0, 'scale': 0.6}),
    ('A_CiobM1', 'rocks/marble_block_a.glb', _F0, -24.0, 30.0, {'coliziune': 'none', 'along': 10.0, 'scale': 0.8}),
    ('A_CiobM2', 'rocks/block_informe_b.glb', _F0, -27.0, -20.0, {'coliziune': 'none', 'along': 18.0, 'scale': 0.8}),
    ('A_CiobR1', 'rocks/marble_block_a.glb', _F0, 8.6, -15.0, {'coliziune': 'none', 'along': 12.0, 'scale': 0.5}),
    ('A_CiobR2', 'rocks/rubble_pile_b.glb', _F0, 9.5, 40.0, {'coliziune': 'none', 'along': 19.5, 'scale': 0.5}),
    ('A_CiobR3', 'rocks/block_informe_b.glb', _F0, 11.0, 80.0, {'coliziune': 'none', 'along': 22.5, 'scale': 0.5}),
    ('A_CiobR4', 'rocks/marble_block_b.glb', _F0, 9.0, 25.0, {'coliziune': 'none', 'along': 34.5, 'scale': 0.4}),
    ('A_CiobR5', 'rocks/rubble_pile_a.glb', _F0, 11.0, -30.0, {'coliziune': 'none', 'along': 37.0, 'scale': 0.5}),
    # ---- dreapta: cordonul de blocuri pe banca dintre berma si buza (FANTOME, dincolo de berma).
    ('A_RGa', 'rocks/block_stack_a.glb', _F0, 10.0, 4.0, {'coliziune': 'none', 'along': -17.0, 'scale': 1.2}),
    ('A_RGb', 'rocks/marble_block_c.glb', _F0, 10.4, 88.0, {'coliziune': 'none', 'along': -13.2}),
    ('A_RGc', 'rocks/marble_block_a.glb', _F0, 10.8, 25.0, {'coliziune': 'none', 'along': -10.8}),
    ('A_RMa', 'rocks/block_stack_b.glb', _F0, 10.0, -3.0, {'coliziune': 'none', 'along': 2.0, 'scale': 1.3}),
    ('A_RMb', 'rocks/marble_block_b.glb', _F0, 10.5, 10.0, {'coliziune': 'none', 'along': 5.6}),
    ('A_RLampa', 'props/work_lamp.glb', _F0, 9.2, 200.0, {'coliziune': 'none', 'along': 9.0}),
    ('A_RSanie', 'props/museum_set_sled.glb', _F0, 10.8, 80.0, {'coliziune': 'none', 'along': 15.0, 'scale': 1.4}),
    # Muzeul la scara mare pe banca din dreapta (in bara: roata si vagonetul la dreapta magaziei): roata de
    # fir 3,2 m si vagonetul cu bloc.
    ('A_MuzeuRoata', 'props/museum_set_wheel.glb', _F0, 10.4, -70.0, {'coliziune': 'none', 'along': 25.5, 'scale': 1.6}),
    ('A_MuzeuVagonet', 'props/museum_set_cart.glb', _F0, 10.6, 4.0, {'coliziune': 'none', 'along': 30.5, 'scale': 1.6}),
    ('A_RSa', 'rocks/block_stack_a.glb', _F0, 10.0, 6.0, {'coliziune': 'none', 'along': 41.0, 'scale': 1.3}),
    ('A_RSb', 'rocks/marble_block_c.glb', _F0, 10.6, 82.0, {'coliziune': 'none', 'along': 44.5}),
    ('A_RSc', 'rocks/block_informe_a.glb', _F0, 10.6, 30.0, {'coliziune': 'none', 'along': 47.5}),
    ('A_RTa', 'rocks/block_stack_b.glb', _F0, 10.0, -5.0, {'coliziune': 'none', 'along': 52.0, 'scale': 1.3}),
    ('A_RTb', 'rocks/marble_block_a.glb', _F0, 10.8, 15.0, {'coliziune': 'none', 'along': 55.5}),
    # Lampa de lucru inaintea excavatorului-hazard (valul 1).
    ('A_Lampa', 'props/work_lamp.glb', 0.046, 9.5, 180.0),
    # Valul 1: gramezile R1 (solide, fara incident pe ProbeRace) si R2 (fantome, coada excavatorului).
    ('A_R1a', 'rocks/block_stack_b.glb', 0.03, 10.0, 3.0, {'along': 0.0, 'scale': 1.4}),
    ('A_R1b', 'rocks/block_stack_a.glb', 0.03, 9.9, -5.0, {'along': 3.3, 'scale': 1.2}),
    ('A_R1c', 'rocks/marble_block_c.glb', 0.03, 9.9, 90.0, {'along': -3.7, 'scale': 1.2}),
    ('A_R1d', 'rocks/marble_block_a.glb', 0.03, 10.9, 20.0, {'along': 1.4, 'scale': 1.1}),
    ('A_R1e', 'rocks/block_informe_b.glb', 0.03, 9.6, 35.0, {'along': 5.8, 'scale': 0.9}),
    ('A_R2a', 'rocks/block_stack_a.glb', 0.0415, 10.0, 6.0, {'coliziune': 'none', 'along': 0.0, 'scale': 1.4}),
    ('A_R2b', 'rocks/block_stack_b.glb', 0.0415, 9.9, -4.0, {'coliziune': 'none', 'along': -3.3, 'scale': 1.2}),
    ('A_R2c', 'rocks/marble_block_b.glb', 0.0415, 10.6, 15.0, {'coliziune': 'none', 'along': 3.0, 'scale': 1.1}),
    ('A_R2d', 'rocks/block_informe_b.glb', 0.0415, 9.7, -30.0, {'coliziune': 'none', 'along': -6.3}),
    # Liziera verde-galbena sub platou (dreapta): castanii SUB fata de 10 m, doar coroana trece de buza;
    # ginestra pe panta lina de la start.
    ('A_Castan1', 'plants/chestnut_tree_a.glb', 0.028, 21.0, 30.0, {'coliziune': 'trunk'}),
    ('A_Castan2', 'plants/chestnut_tree_b.glb', 0.036, 23.0, -40.0, {'coliziune': 'trunk'}),
    ('A_Castan3', 'plants/chestnut_tree_a.glb', 0.055, 22.0, 110.0, {'coliziune': 'trunk'}),
    ('A_Ginestra1', 'plants/ginestra_fiorita.glb', 0.004, 17.0, 0.0, {'scale': 1.3}),
    ('A_Ginestra2', 'plants/ginestra_fiorita.glb', 0.009, 19.0, 70.0, {'scale': 1.3}),
    ('A_Ginestra3', 'plants/ginestra_fiorita.glb', 0.0135, 17.5, 140.0, {'scale': 1.3}),
    ('A_Ginestra4', 'plants/ginestra_fiorita.glb', 0.0185, 18.0, 210.0, {'scale': 1.3}),
    ('A_Ginestra5', 'plants/ginestra_fiorita.glb', 0.0055, 21.0, 280.0, {'scale': 1.3}),
]

# Cotele: terenul minim de sub amprenta - 3 cm, din `ProbeCarraraMontaj -- --decor` (piesele cu mai multe
# noduri) si din `--under --scan` (piesele coapte intr-un singur buffer nu apar in `--decor`).
# Castanii: terenul sub TRUNCHI (coroana acopera fata). Ginestra pe panta: minimul de sub tufa.
KIT_Y = {
    "A_Lampa": 24.67,
    # Runda "grila": din `--under --scan` pe platou (pas 2 m lateral, 0,0025 in lung), minimul de sub
    # amprenta - 8 cm (scanul e rotunjit la 0,1 m).
    "A_CisternaA": 24.72, "A_CisternaB": 24.72, "A_RezervorG": 24.72, "A_Turn": 24.42, "A_G0": 24.82,
    "A_G1a": 24.62, "A_G1b": 24.62, "A_G1c": 24.62, "A_Container": 24.62,
    "A_Tambur": 24.62, "A_Semn": 24.62, "A_ExcavatorDecor": 24.52, "A_ExcBloc": 24.62, "A_MuzeuRoata": 24.62,
    "A_MuzeuVagonet": 24.62, "A_Moloz1": 24.32, "A_Informe1": 24.52, "A_Informe2": 24.62,
    "A_D1": 24.72, "A_D2": 24.62, "A_D3": 24.62, "A_D4": 24.62, "A_D5": 24.52, "A_D6": 24.52, "A_D7": 24.42,
    "A_D8c": 24.32, "A_D9": 24.32, "A_D10": 24.22,
    "A_RGa": 24.72, "A_RGb": 24.62, "A_RGc": 24.62, "A_RMa": 24.62, "A_RMb": 24.62, "A_RLampa": 24.62,
    "A_RSanie": 24.60, "A_RSa": 24.62, "A_RSb": 24.62, "A_RSc": 24.62, "A_RTa": 24.62, "A_RTb": 24.62,
    # Runda 2, acelasi scan.
    "A_Sopron": 24.52, "A_CisternaC": 24.52, "A_CisternaD": 24.52, "A_Castan4": 24.42, "A_Castan5": 24.32, "A_Castan6": 24.62, "A_Ginestra6": 24.52, "A_Ginestra7": 24.42, "A_Castan7": 20.17, "A_Castan8": 20.17,
    "A_Rezervor": 24.39, "A_Foreza": 24.37,
    # Runda 3, peretele: din scanul lateral -60..-30 (teren 24,3-24,9; capetele spre faleza portalului urca).
    "A_Perete1_0": 24.75, "A_Perete1_1": 24.30, "A_Perete1_2": 24.30, "A_Perete1_3": 24.30, "A_Perete1_4": 24.30, "A_Perete1_5": 24.30, "A_Perete1_6": 24.30, "A_Perete1_7": 24.30, "A_Perete1_8": 24.30, "A_Perete2_0": 24.75, "A_Perete2_1": 24.30, "A_Perete2_2": 24.30, "A_Perete2_3": 24.30, "A_Perete2_4": 24.30, "A_Perete2_5": 24.30, "A_Perete2_6": 24.30,
    "A_Perete3_0": 24.40, "A_Perete3_1": 24.40, "A_Perete3_2": 24.40, "A_Perete3_3": 24.40, "A_Perete3_4": 24.40,
    # Runda 4, cioburile: terenul de pe umeri e 24,6-24,7 (scanul de platou).
    "A_CiobL1": 24.62, "A_CiobL2": 24.62, "A_CiobL3": 24.62, "A_CiobL4": 24.62, "A_CiobL5": 24.62, "A_CiobL6": 24.62, "A_CiobL7": 24.62, "A_CiobL8": 24.62, "A_CiobL9": 24.62, "A_CiobL10": 24.62, "A_CiobL11": 24.62, "A_CiobM1": 24.62, "A_CiobM2": 24.62, "A_CiobR1": 24.62, "A_CiobR2": 24.62, "A_CiobR3": 24.62, "A_CiobR4": 24.62, "A_CiobR5": 24.62,
    "A_P1a": 24.62, "A_P1b": 24.61, "A_P1f": 24.56,
    "A_P1g": 24.62, 
    "A_P2f": 24.49, "A_P2g": 24.60, "A_R1a": 24.67, "A_R1b": 24.67, "A_R1c": 24.67, "A_R1d": 24.67,
    "A_R1e": 24.67, "A_R2a": 24.67, "A_R2b": 24.67, "A_R2c": 24.67, "A_R2d": 24.67,
    "A_Castan1": 20.17, "A_Castan2": 20.17, "A_Castan3": 20.17,
    "A_Ginestra1": 20.17, "A_Ginestra2": 20.17, "A_Ginestra3": 20.17, "A_Ginestra4": 20.17, "A_Ginestra5": 20.17,
}
