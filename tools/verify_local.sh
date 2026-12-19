#!/usr/bin/env bash
# Verificarea de dinainte de merge, LOCAL — inlocuieste CI-ul de pe GitHub.
#
# De ce local (oct 2026): CI-ul pe Linux rula la fiecare push, pe orice ramura,
# plus inca o data pe fiecare PR, fara limita de timp. In septembrie a ars
# ~36.800 de minute — 90 de joburi au stat cate 6 ore agatate intr-o sonda — si
# a epuizat bugetul comun cu build-ul de iOS. Aceleasi verificari ruleaza aici
# pe Godot-ul de Windows, gratis, cu limita de timp pe fiecare pas.
#
# Se ruleaza din radacina worktree-ului care urmeaza sa intre in main (dupa ce
# ai adus main-ul in ramura), INAINTE de merge-ul PR-ului:
#
#   bash tools/verify_local.sh             # import + toate verificarile
#   bash tools/verify_local.sh --no-import # sare peste import (cache proaspat)
#
#   bash tools/verify_local.sh --print-dirs # doar arata unde merg log-urile/save-ul
#
# Iese cu 0 doar daca toate verificarile trec. Log-urile raman in
# $VERIFY_LOGS (implicit un folder temporar al worktree-ului), numite dupa pas.
#
# Godot: variabila GODOT, altfel calea standard de pe masina de dezvoltare.

set -uo pipefail

GODOT="${GODOT:-/d/GameDev/Godot_v4.7-stable_win64_console.exe}"
# Log-urile si save-ul sondelor sunt ale WORKTREE-ULUI (#722): `user://` si
# folderul temporar sunt comune tuturor worktree-urilor, iar doua verificari
# paralele isi stergeau una alteia log-urile (`rm -f` de mai jos) si isi
# migrau/rescriau save-ul. Cheia = numele folderului + cksum pe calea absoluta,
# in forma Windows (`pwd -W` din Git Bash: /tmp si /c/Users/.../Temp sunt
# acelasi folder) si cu litere mici (D:/ si d:/ la fel). Acelasi worktree ->
# aceeasi cheie la fiecare rulare. VERIFY_LOGS si TOY_RACER_SAVE_DIR setate de
# apelant castiga, ca inainte.
WT_ABS="$(pwd -W 2>/dev/null || pwd -P)"
WT_LOWER="$(printf '%s' "$WT_ABS" | tr 'A-Z' 'a-z')"
WT_KEY="$(basename "$WT_LOWER" | tr -c 'a-z0-9_.\n-' '_')_$(printf '%s' "$WT_LOWER" | cksum | cut -d' ' -f1)"
LOGS="${VERIFY_LOGS:-${TMPDIR:-/tmp}/verify_local_$WT_KEY}"
SAVE_DIR="${TOY_RACER_SAVE_DIR:-user://verify_local_save_$WT_KEY/}"
STEP_TIMEOUT="${STEP_TIMEOUT:-900}"   # secunde pe pas; un pas agatat pica, nu blocheaza
DO_IMPORT=1
PRINT_DIRS=0
for a in "$@"; do
	case "$a" in
		--no-import) DO_IMPORT=0 ;;
		--print-dirs) PRINT_DIRS=1 ;;
		*) echo "argument necunoscut: $a"; exit 2 ;;
	esac
done

if [ ! -f project.godot ]; then
	echo "Ruleaza din radacina proiectului (unde e project.godot)."
	exit 2
fi
if [ $PRINT_DIRS -eq 1 ]; then
	echo "worktree: $WT_ABS"
	echo "log-uri:  $LOGS"
	echo "save:     $SAVE_DIR"
	exit 0
fi
if [ ! -x "$GODOT" ] && [ ! -f "$GODOT" ]; then
	echo "Nu gasesc Godot la $GODOT — seteaza GODOT=..."
	exit 2
fi
mkdir -p "$LOGS"
rm -f "$LOGS"/*.log
# Save-urile jocului (settings/records/career/fantome) merg intr-un director
# propriu, nu in user:// real: orice sonda trece prin GameState._ready, care
# incarca si — pe un save vechi — MIGREAZA fisierele (#690, SaveSchema).
# Directorul e al worktree-ului (SAVE_DIR, sus).
export TOY_RACER_SAVE_DIR="$SAVE_DIR"
echo "Log-uri in $LOGS, save-ul sondelor in $TOY_RACER_SAVE_DIR"

FAILED=()
PASSED=()
ERR_PATTERN='SCRIPT ERROR|Parse Error|Failed to load|Failed to instantiate|Cannot open file'

# run_step <nume> <log> <regex de terminare> -- <argumente godot...>
# Pica daca pasul depaseste STEP_TIMEOUT, daca lipseste linia de terminare
# (sonda a murit inainte de verdict), daca iese cu cod != 0 sau daca scrie
# "VERDICT: PROBLEMA".
run_step() {
	local name="$1" log="$2" done_re="$3"
	shift 4
	local t0=$SECONDS
	printf '%-58s ' "$name"
	timeout "$STEP_TIMEOUT" "$GODOT" "$@" > "$LOGS/$log" 2>&1
	local status=$?
	local dt=$((SECONDS - t0))
	local why=""
	if [ $status -eq 124 ]; then
		why="AGATAT (peste ${STEP_TIMEOUT}s)"
	elif ! grep -qE "$done_re" "$LOGS/$log"; then
		why="n-a ajuns la verdict"
	elif [ $status -ne 0 ]; then
		why="cod de iesire $status"
	elif grep -q 'VERDICT: PROBLEMA' "$LOGS/$log"; then
		why="VERDICT: PROBLEMA"
	fi
	if [ -z "$why" ]; then
		echo "OK   (${dt}s)"
		PASSED+=("$name")
	else
		echo "PICA (${dt}s) — $why — vezi $LOGS/$log"
		FAILED+=("$name")
	fi
}

if [ $DO_IMPORT -eq 1 ]; then
	# Dupa un merge, scenele pot cere resurse inca neimportate (memoria
	# `merge-curat-scena-stricata`). Doua treceri, ca in CI: unele resurse
	# depind de altele.
	#
	# Fiecare trecere se verifica (#717). Inainte ambele coduri de iesire erau
	# ignorate, iar testul de fum cauta in log doar erori de script/parse/load,
	# deci un segfault al editorului headless (redeschiderea scenelor din
	# .godot/editor/editor_layout.cfg) trecea drept import reusit.
	printf '%-58s ' "Import resurse"
	import_t0=$SECONDS
	import_why=""
	: > "$LOGS/import.log"
	for import_pass in 1 2; do
		timeout "$STEP_TIMEOUT" "$GODOT" --headless --path . --import >> "$LOGS/import.log" 2>&1
		import_status=$?
		if [ -z "$import_why" ]; then
			if [ $import_status -eq 124 ]; then
				import_why="trecerea $import_pass AGATATA (peste ${STEP_TIMEOUT}s)"
			elif [ $import_status -ne 0 ]; then
				import_why="trecerea $import_pass: cod de iesire $import_status"
			fi
		fi
	done
	if [ -z "$import_why" ] && grep -qE 'CrashHandlerException|signal 11' "$LOGS/import.log"; then
		import_why="crash in log (CrashHandlerException / signal 11)"
	fi
	if [ -z "$import_why" ]; then
		echo "OK   ($((SECONDS - import_t0))s)"
		PASSED+=("Import resurse")
	else
		echo "PICA ($((SECONDS - import_t0))s) — $import_why — vezi $LOGS/import.log"
		FAILED+=("Import resurse")
	fi
fi

# Testul de fum: scena principala porneste fara erori de script/parse/load.
printf '%-58s ' "Pornirea jocului (scena principala, 180 de cadre)"
timeout "$STEP_TIMEOUT" "$GODOT" --headless --path . --quit-after 180 > "$LOGS/run.log" 2>&1
smoke_status=$?
if [ $smoke_status -eq 124 ]; then
	echo "PICA — AGATAT"
	FAILED+=("Pornirea jocului")
elif grep -nEi "$ERR_PATTERN" "$LOGS/run.log" ${DO_IMPORT:+"$LOGS/import.log"} 2>/dev/null | head -20 > "$LOGS/erori.txt" && [ -s "$LOGS/erori.txt" ]; then
	echo "PICA — erori de script/parse/load:"
	sed 's/^/    /' "$LOGS/erori.txt"
	FAILED+=("Pornirea jocului")
else
	echo "OK"
	PASSED+=("Pornirea jocului")
fi

# Fisiere de joc pe disc, dar nu in git. Build-ul de iOS se face pe GitHub din
# checkout, deci ce n-a fost comis lipseste pe telefon — fara nicio eroare:
# imaginile din CURSA RAPIDA (nov 2026) au stat necomise si cartonasele aratau
# placeholder-ul doar pe mobil. Pica la orice fisier neignorat si necomis din
# folderele care intra in export; doar AVERTIZEAZA pentru pistele din
# TRACK_SCENES fara imagine (placeholder-ul e un fallback legitim).
printf '%-58s ' "Assets necomise (lipsesc din build-ul de pe GitHub)"
untracked=$(git ls-files --others --exclude-standard -- assets scenes scripts)
if [ -n "$untracked" ]; then
	echo "PICA — pe disc, dar nu in git:"
	echo "$untracked" | head -20 | sed 's/^/    /'
	FAILED+=("Assets necomise")
else
	echo "OK"
	PASSED+=("Assets necomise")
fi
for scene in $(awk '/const TRACK_SCENES/,/^]/' scripts/autoload/game_state.gd \
		| grep -E '^\s*"res://' | grep -oE 'Track[0-9]+\.tscn' | sed 's/\.tscn$//'); do
	if [ -z "$(git ls-files "assets/ui/track_thumbs/$scene.*" | grep -vE '\.import$')" ]; then
		echo "    avertisment: $scene n-are imagine comisa in assets/ui/track_thumbs/"
	fi
done

# Ce intra in build-ul de magazin (#716): presetul exporta all_resources, asa
# ca orice demo de addon sau poza de referinta neignorata ajunge in pachet fara
# sa observe cineva (road_demos/, postere Okinawa, r27_ref.jpeg). Garda pica la
# un folder nou de top sau la o cale de demo/referinta, si tipareste marimea pe
# folder ca cifra sa se vada la fiecare verificare.
printf '%-58s ' "Continutul exportului (fara demo-uri si referinte)"
if bash tools/export_inventory.sh > "$LOGS/export_inventory.log" 2>&1; then
	echo "OK"
	PASSED+=("Continutul exportului")
else
	echo "PICA — vezi $LOGS/export_inventory.log"
	grep '^PICA' "$LOGS/export_inventory.log" | head -10 | sed 's/^/    /'
	FAILED+=("Continutul exportului")
fi
grep '^export ' "$LOGS/export_inventory.log" | sed 's/^/    /'

# Restul pasilor sunt aceiasi ca in vechiul ci.yml; motivarea fiecaruia e in
# sonda respectiva.
run_step "Garda de draw call-uri (materiale per pista)" probe_decor.log 'VERDICT:' -- \
	--headless --path . --script res://tools/probe_decor.gd
run_step "Anti-blocaj in peretii de canion" cliff.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeRace.tscn -- --mode=cliff --track=0
run_step "Taieturi (cut_wall) cu corp solid: Cappadocia" cut_wall_13.log 'VERDICT' -- --headless --fixed-fps 60 --path . res://tools/ProbeCutWall.tscn -- --track=13
run_step "Taieturi (cut_wall) cu corp solid: Serengeti" cut_wall_14.log 'VERDICT' -- --headless --fixed-fps 60 --path . res://tools/ProbeCutWall.tscn -- --track=14
run_step "Taieturi (cut_wall) cu corp solid: Machu Picchu" cut_wall_15.log 'VERDICT' -- --headless --fixed-fps 60 --path . res://tools/ProbeCutWall.tscn -- --track=15
run_step "Taieturi (cut_wall) cu corp solid: Fiordland" cut_wall_16.log 'VERDICT' -- --headless --fixed-fps 60 --path . res://tools/ProbeCutWall.tscn -- --track=16
run_step "Coliziunea stancilor urmareste silueta" rockfit.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . --script res://tools/probe_rock_fit.gd -- --no-batch
run_step "Decorul nu intra peste asfalt" overlap.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . --script res://tools/probe_decor_overlap.gd -- --no-batch
run_step "Reintrarea pe sosea dupa iesirea pe nisip" reentry.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeReentry.tscn -- --mode=drive --track=0
run_step "Camera in caverna (tot intervalul de slidere)" cavecam.log 'TOATE OK|PICAT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeCavecam.tscn
run_step "Mareea Ha Long: zona pe banda, prin apa ~80% din viteza" maree_vad.log 'REZULTAT FINAL:' -- 	--headless --fixed-fps 60 --path . res://tools/ProbeMareeVad.tscn
run_step "Mareea Ha Long: banda inundata e banda, nu offroad" maree_offroad.log 'REZULTAT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeMareeOffroad.tscn
run_step "Jonca Ha Long: pe apa, prin vadul de pe canal" halong_boat.log 'REZULTAT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeHalongBoat.tscn
run_step "Strivit: turbo-ul nu scoate masina din strivire" crush_turbo.log 'VERDICT:' -- 	--headless --fixed-fps 60 --path . res://tools/ProbeCrushTurbo.tscn
run_step "Feed-ul de contact: perete, razuire, masina" contact_feed.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeContactFeed.tscn
run_step "Motor cu trepte si sarcina (sunet): caderi la schimbare, zumzet sub gaz" engine_voice.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeEngineVoice.tscn
run_step "Rateuri la ridicarea gazului (sunet): sansa, cooldown, doar turatie mare" lift_pops.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeLiftPops.tscn
run_step "Scrasnet dupa alunecare (sunet): volum/pitch cu unghiul, sisait pe pietris" slip_squeal.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeSlipSqueal.tscn
run_step "Vocile suprafetelor (sunet): iarba/pietris/apa, cross-fade, bordura, pista reala" surface_voice.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeSurfaceVoice.tscn
run_step "Turbo (sunet): click, suvoi cat arde, sisait la capat" turbo_sound.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeTurboSound.tscn
run_step "Vant (sunet): mut sub jumatate din viteza, urca spre plafon" wind.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeWind.tscn
run_step "Sunet de impact: straturi dupa putere, variante, conducta" impact_sound.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeImpactSound.tscn
run_step "Rocket start (sunet): clichet cat tii TURBO, arc la GO doar pe rocket" rocket_start.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeRocketStart.tscn
run_step "Bucle de contact: razuire, frecare, fara hartuiala la palpaire" scrape_loop.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeScrapeLoop.tscn
run_step "Aterizare: bufnitura dupa viteza de cadere, strat greu" land_thud.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeLandThud.tscn
run_step "Impacturi pozitionale: cine m-a lovit, AI-AI, pool de 4" positional_hits.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbePositionalHits.tscn
run_step "Claxon de jucarie: ranchiuna, frecare, pauze, raza" horn.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeHorn.tscn
run_step "Stinger de pozitie: urcare, coborare, coalescare, cablaj" stinger.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeStinger.tscn
run_step "Hazarde mobile: sunet de contact (bariera, autobuz)" hazard_sound.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeHazardSound.tscn
run_step "Decor lovit: sunet de tac, pauza, prioritate" prop_knock.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbePropKnock.tscn
run_step "Catalogul de sunete: registru, bucle intregi, una-lovituri" audio_catalog.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeAudioCatalog.tscn
run_step "Muzica: bus si slider, treceri, pista, pauza, cablaj" music.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeMusic.tscn
run_step "Sunetele noi: interfata, semnale de cursa, voci de motor, Monument Valley" sound_wiring.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeSoundWiring.tscn
run_step "Volan: se strange cu viteza, drift scutit, netezire" steer_speed.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeSteerSpeed.tscn
run_step "Perete: razuire pastreaza viteza, frontal opreste, anti-lipire" wall_glance.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeWallGlance.tscn
run_step "Rasturnat: se intoarce pe roti pe loc, plasa pentru loc invalid" upright.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeUpright.tscn
run_step "Body jolt: caroseria vizuala la impact, revenire, compunere" body_jolt.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeBodyJolt.tscn
run_step "Scantei de contact: razuire, rafala, frecare intre masini" contact_sparks.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeContactSparks.tscn
run_step "Fum si urme de drift dupa unghiul de alunecare" drift_smoke.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeDriftSmoke.tscn
run_step "Praful de aterizare, colorat dupa suprafata" landing_dust.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeLandingDust.tscn
run_step "Soferul: tresarire, tremur, privire, pumn" driver_react.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeDriverReact.tscn
run_step "Decor lovit: aschii, butoi knockable, plafon" prop_debris.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbePropDebris.tscn
run_step "Tufe: frunze si franare usoara" soft_veg.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeSoftVeg.tscn
run_step "Jucaria: antena cu arc, cheia de intors si zdranganeala pe teren aspru, fara intrari in caroserie" toy_animation.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeToyAnimation.tscn
run_step "Camera la izbituri: kick, hit-stop, atacator" impact_camera.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeImpactCamera.tscn
run_step "Race: ImpactFeel cablat (kick, hit-stop, final)" impact_wiring.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeImpactWiring.tscn
run_step "Tururi si ordine de sosire: repunere langa linie, locul final real" finish_order.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeFinishOrder.tscn
run_step "Ecarturi la sosire: exact in fata, estimat in spate, inghetate, pe ecran" race_gaps.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeRaceGaps.tscn
run_step "Podium si ecran de rezultate: trepte, etichete, panou, cupa, scena libera" podium.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbePodium.tscn
run_step "Popup de pozitie: debounce, numaratoare, final" position_popup.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbePositionPopup.tscn
run_step "AI care reactioneaza: clatinare, ranchiuna, cinstit" ai_react.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeAiReact.tscn
run_step "Vibratie: marime, ritm, setare, cablaj" haptics.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeHaptics.tscn
run_step "Linii de viteza: prag, monotonie, turbo" speed_lines.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeSpeedLines.tscn
run_step "Hazarde mobile: kick de camera, fara hit-stop" hazard_kick.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeHazardKick.tscn
run_step "Spin-out: asistenta intoarce masina, nu strica driftul" spinout.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeSpinout.tscn
run_step "Aer: gazul apleaca botul, frana il ridica, AI neutru" air_control.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeAirControl.tscn
run_step "Slipstream: aspiratie doar in con, fara lipire" slipstream.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeSlipstream.tscn
run_step "Bordura: scutura suspensia doar in viteza" kerb.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeKerb.tscn
run_step "Rezervor sigilat: bara nu se incarca, arderea merge" sealed_turbo.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeSealedTurbo.tscn
run_step "Fantoma: inregistrare, fisier, redare" ghost.log 'VERDICT:' -- --headless --fixed-fps 60 --path . res://tools/ProbeGhost.tscn
run_step "Bolovanul de pe buza + directie inversata" rim_boulder.log 'VERDICT:' -- 	--headless --fixed-fps 60 --path . res://tools/ProbeRimBoulder.tscn
run_step "Registrul MeshCpu (citiri GPU refolosite)" meshcpu.log 'MeshCpu:' -- \
	--headless --path . res://tools/ProbeMeshCpu.tscn
# Maparea atingere -> comanda. Pe iPhone, sageata DREAPTA vira la STANGA:
# butoanele erau desenate amandoua in stanga ecranului, iar directia se decidea
# din `pos.x < size.x/2`. Nicio captura nu putea prinde asta — o captura arata
# unde e desenat butonul, nu ce face. Verifica si ca discurile apasate
# simultan (gaz+drift, gaz+turbo) nu se ating.
run_step "Controale touch: maparea si distantele" touch_zones.log 'VERDICT:' -- \
	--headless --path . res://tools/ProbeTouchZones.tscn
# Maneta (gamepad), pe evenimente sintetice: stick si triggere analogice, cruce
# si butoane, Y = reset, START = pauza, iar fara maneta tastele si touch-ul dau
# exact ce dadeau inainte.
run_step "Maneta: stick, triggere, butoane, pauza, tastele neschimbate" gamepad.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeGamepad.tscn
# Meniurile, parcurse numai cu maneta pe meniul real: buton implicit, chenar,
# tot ce se apasa se poate alege si ajunge, foi modale, rezultate surde 0,8 s.
run_step "Maneta in meniuri: alegere, chenar, foi modale, indicii" gamepad_menus.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeGamepadMenus.tscn
# Mai multi oameni in cursa (split-screen, pasul 2): fiecare cu dispozitivul,
# RESET-ul si sosirea lui; cu un singur om, nimic schimbat.
run_step "Oameni in cursa: sursa pe dispozitiv, doi oameni, sosirea tuturor" humans.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeHumans.tscn
# Ecranul impartit (split-screen, pasul 3): doua vederi pe aceeasi lume, camera
# si HUD-ul fiecarui om, podiumul pe tot ecranul; cu un om, niciun ecran impartit.
run_step "Ecran impartit: doua vederi, camera si HUD per om, podium intreg" split_screen.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeSplitScreen.tscn
# Sunetul in doi (split-screen, pasul 4): a doua vedere asculta lumea, iar ce
# taie jocul dupa distanta tine cont de amandoua urechile.
run_step "Ecran impartit: a doua ureche (ascultare, raze, podium)" split_sound.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeSplitSound.tscn
# PLAYERS 1 / 2 in QUICK RACE (split-screen, pasul 5): cu 1, nimic schimbat; cu 2,
# fiecare om pe jumatatea lui de tastatura si alta masina deschisa; cupa ramane
# pentru un om.
run_step "Quick Race: PLAYERS 1 / 2, locurile oamenilor" players.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbePlayers.tscn
run_step "Turul ghidat: indicii la gest, SKIP, salvare, SETTINGS, layout" tutorial.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeTutorial.tscn
# Fara QUIT pe mobil (#692): Apple respinge aplicatiile cu buton de iesire.
# Meniul real, cu etichetele de platforma simulate; plus coloana fara gol si
# nicio alta iesire (`quit(`) in scenes/ si scripts/.
run_step "Meniul principal: fara QUIT pe iOS/Android, intreg" main_menu_quit.log 'VERDICT:' -- \
	--headless --path . res://tools/ProbeMainMenuQuit.tscn

# Garajul: normalizarea barelor pe intervalul REAL al masinilor, masa ca axa
# cu semn (nu bara care se umple), conturul-fantoma bidirectional si
# incadrarea vitrinei 3D. Cifrele brute din vechiul garaj nu spuneau nimic,
# iar o incadrare pe factor fix taia masina de indata ce panoul ii musca
# din latime (prima captura).
run_step "Garajul: bare, masa si incadrarea vitrinei" garage.log 'probe_garage:' -- \
	--headless --path . res://tools/ProbeGarage.tscn -- --check

# Serengeti (#501-#503). Animalele care traverseaza calca pe sol pe toata
# cursa (vacile de pe coama parcau la 5-21 m peste versant) si merg cu fata
# inainte (elefantul avea trompa pe +Z); figurantii si turma de fundal nu stau
# in copaci sau stanci, nici cocotati pe ele (157 din 856 de gnu stateau asa).
run_step "Serengeti: traversarile calca pe sol, cu fata inainte" hazard_ground.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeHazardGround.tscn -- --track=7
run_step "Angkor: elefantul se intoarce doar vizual, cu fata inainte" hazard_ground_angkor.log 'VERDICT:' -- 	--headless --fixed-fps 60 --path . res://tools/ProbeHazardGround.tscn -- --track=angkor
# Angkor, templul prin care se trece (19 nov 2026, cererea dezvoltatorului): soseaua sta >= 85 m in
# masiv, inchisa de tub, cu modelul ca singura piele, camera si intunericul puse, sala lata si
# gongurile pe carosabil cu o trecere curata. Si gongul insusi: pendul fizic, masa decide, nu arunca
# soferul. Amandoua au sabotaj pe fiecare contract (`-- --sabotaj=<nume>`).
run_step "Angkor: soseaua trece prin templu, cu gongurile in el" angkor_templu.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeAngkorTemplu.tscn
run_step "Gongul de templu: masa decide, nu arunca soferul" gong.log 'PROBE GONG:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeGong.tscn
# Angkor, templul vertical (6 dec 2026, cererea dezvoltatorului): patru statui care scuipa foc pe
# rampa in spirala, alternand atrium / zid, la 5 s, pe rand. Jetul aprinde doar in rafala, dupa un
# avertisment vizibil, acopera doar jumatatea lui de drum, iar AI-ul il citeste si ajunge sa-l
# ocoleasca (privire pana la statuia urmatoare, piciorul ridicat pe partea care arde). Sabotaj pe
# fiecare contract.
run_step "Angkor: statuile de foc din templul vertical" fire_statue.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeFireStatue.tscn
# Angkor, pasul 6 (perdeaua, turnurile Bayon, balustradele, musonul). Adusa aici la 6 dec 2026: n-a
# fost in verificare si a prins, rulata de mana, doua goluri de balustrada latite de la 7 la 12 m de
# o rotunjire din generator, cand turul s-a lungit.
run_step "Angkor: perdeaua, turnurile, golurile balustradei, musonul" angkor_pas6.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeAngkorPas6.tscn
run_step "Serengeti: animalele nu stau in copaci si stanci" animal_overlap.log 'VERDICT:|PICAT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeAnimalOverlap.tscn -- --track=7 --no-batch
# Cariera pasul 1: config validat (cu sabotaj), persistenta pe pista, stampile
# calculate si gating-ul lumilor, versiune necunoscuta lasata neatinsa,
# regruparea fara pierderi, raftul numarat in scena si lacatul cursei.
run_step "Cariera: config, persistenta, gating, raft" career.log 'VERDICT:' -- \
	--headless --path . res://tools/ProbeCareer.tscn -- --check
# Masinile se castiga in cariera (19 nov 2026): garajul de start Taxi + Buggy,
# restul la praguri de puncte si zavorate (nu se mai pierd), comutatorul de
# dezvoltator fara scrieri, SELECT refuza o masina incuiata, selectia cade pe
# garajul de start, regulile noi din validate() si textele (rezultate,
# pasaport). Fiecare contract are un --sabotaj=... care il pica.
run_step "Cariera: masini castigate, zavor, garaj, texte" car_unlock.log 'VERDICT:' -- \
	--headless --path . res://tools/ProbeCarUnlock.tscn
# Save-ul (#690): id-uri stabile, migrarea v0 -> v1 cu copie .bak-v0,
# idempotenta, id-uri dormante, fisiere stricate / mai noi, garaj reordonat si
# pista redenumita fara pierderi.
run_step "Save: id-uri, migrare v0 -> v1, dormante, reordonare" save_migration.log 'VERDICT:' -- \
	--headless --path . res://tools/ProbeSaveMigration.tscn
# WORLD CUP: cupele (piste valide, fara dubluri, fara cele excluse), adversarii
# trasi fara repetare (garda armata pe lineup-ul vechi cu doua autobuze),
# baremul 6-5-4-3-2-1 si o cursa reala in cupa (grila, titlu, departajare).
run_step "World Cup: cupe, adversari unici, puncte, cursa" world_cup.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeWorldCup.tscn
# WORLD CUP salvata (CONTINUE / RESET, 19 nov 2026): scrisa la rezultatele
# fiecarei curse cu cursa urmatoare, nimic inainte de prima cursa terminata,
# stearsa dupa ultima; id-uri pe disc; CONTINUE reface cupa, masina si nivelul
# intr-o cursa reala; RESET in doua atingeri, doar pe cupa ei; save-urile
# invalide = absente, versiunea viitoare neatinsa. Sabotaj pe fiecare contract.
run_step "World Cup: cupa salvata, CONTINUE, RESET" world_cup_save.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeWorldCupSave.tscn
# Soferii adversarilor (15 dec 2026): trasi la sorti, distincti, niciodata al
# jucatorului; in cursa rapida din nou la fiecare cursa, in cupa aceiasi pe
# toate cursele si prin save. Placeholderii scosi. Sabotaj pe fiecare contract.
run_step "Soferii adversarilor: tragere, cupa, placeholderi scosi" ai_drivers.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeAiDrivers.tscn
# Nivelurile AI (#682), partea ieftina: profilul implicit = AI-ul de dinainte
# camp cu camp (pe el stau liniile de baza ale ProbeRace si ale carierei),
# firul GameState -> Race -> fiecare AIController (cariera ramane implicita),
# nivelurile ordonate sub referinta si selectorul in ecran. Ecartul pe tur e
# pasul urmator (cursa reala) si unealta lunga tools/ai_skill_gap.sh.
run_step "Niveluri AI: profil implicit, fir, ordine, selector" ai_skill_wiring.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeAiSkillWiring.tscn
# Zarul de nivel: sansa de a citi un hazard si de a lua scurtatura, pe un zar
# cu 6 fete dupa nivel (Bronz 3/1, Argint 4/2, Aur 5/3 fete). Implicitul nu da
# cu zarul; nivelurile sunt mereu un pariu (1-5 fete), o data per trecere, iar
# pe Kyoto zarul chiar se da in cursa reala (hazarde pe ceas + furca).
run_step "Niveluri AI: zarul de hazard si de scurtatura" ai_dice.log 'VERDICT:' -- 	--headless --fixed-fps 60 --path . res://tools/ProbeAiDice.tscn
# Piste vii, declansatoarele (dec 2026): placa calcata de masini + bariera la
# gura scurtaturii (Kyoto: usa trantita, Angkor: podul coborat). Placa schimba
# shortcut_open(), bara nu coboara peste o masina, decizia AI-ului se inchide
# inaintea zidului, inerta in contratimp si in turul ghidat, cooldown, firul in
# scene. Sonda isi ruleaza singura cele sase sabotaje si cere sa fie prinse.
run_step "Piste vii: placa, bariera, gura libera, sabotaje" trigger_gate.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeTriggerGate.tscn
# Evenimentele de tur (Piste vii, dec 2026): `LapEvent` porneste o singura data,
# la turul lui, si e stins in contratimp / turul ghidat / la un tur / cu
# comutatorul; lava de pe Stromboli are aceleasi stadii la aceleasi tururi;
# zavoarele de ploaie si de maree trec prin telegraph si raman; perioada
# eruptiei schimbata in mijlocul ciclului nu da puls fara bubuit; cablajul in
# cursa reala si scenele pilot. Sabotajele (--sabotaj=...) sunt in antetul sondei.
run_step "Evenimente de tur: o data, stinse, lava, zavoare, eruptie" lap_events.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeLapEvents.tscn
# Coroana punctata fara miez (dec 2026, alegerea dezvoltatorului): miezul
# `*_Core` nu se mai deseneaza in culoare, ramane doar arunca-umbra; pe Low nici
# padurea nu-l mai pastreaza. Pe Okinawa, Kyoto, Carrara, Angkor + Kyoto pe Low;
# sabotajul (miezul desenat ca inainte) trebuie sa pice.
run_step "Coroana punctata: miezul doar umbra" core_shadow.log 'VERDICT' -- \
	--headless --path . res://tools/ProbeCoreShadow.tscn
run_step "Coroana punctata: sabotajul miezului e prins" core_shadow_sab.log 'VERDICT OK' -- \
	--headless --path . res://tools/ProbeCoreShadow.tscn -- --sabotage
# Contopirea loturilor (dec 2026): MultiMesh-urile vecine cu aceeasi cheie de
# randare se strang pe celula; numaratoarea pe cheie (mesh, material, umbra)
# ramane identica cu si fara contopire pe Okinawa, Jodhpur, Fiordland. Doua
# sabotaje (un lot pierdut, o sursa dublata) trebuie sa pice.
run_step "Contopirea loturilor: aceleasi instante" mmi_merge.log 'VERDICT' -- \
	--headless --path . res://tools/ProbeMmiMerge.tscn
run_step "Contopirea loturilor: lot pierdut e prins" mmi_merge_sab1.log 'VERDICT OK' -- \
	--headless --path . res://tools/ProbeMmiMerge.tscn -- --sabotaj=pierdut
run_step "Contopirea loturilor: sursa dublata e prinsa" mmi_merge_sab2.log 'VERDICT OK' -- \
	--headless --path . res://tools/ProbeMmiMerge.tscn -- --sabotaj=dublu
# CREDITS (#691): assets/CREDITS.md ajunge in export (include_filter), fiecare
# addon / LICENSE_*.txt / font are intrare, fiecare intrare apare pe ecran cu
# autor si licenta, motorul din API, layout la 1280x720 si pe telefon.
run_step "Credite: sursa in export, inventar, ecran, layout" credits.log 'VERDICT:' -- \
	--headless --path . res://tools/ProbeCredits.tscn
# Localizarea (nov 2026): fiecare .po are exact textele din toy_racer.pot, cu
# aceiasi substituenti; in japoneza niciun text englezesc pe ecranele reale;
# fiecare glifa vine din fonturile livrate (Barlow / Noto Sans JP), nu din
# sistem; textele incap la 1280x720, 4:3 si pe iPhone in fiecare limba; limba
# telefonului, alegerea salvata si schimbarea pe loc din SETTINGS.
run_step "Localizare: catalog, scurgeri, glife, incadrare, limba" localization.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeLocalization.tscn
# QUICK RACE (#680): grila arata exact pistele de lansare, fara bancurile de
# test (Dunele, Okinawa manual), fara doua cartonase "Okinawa"; cariera si
# cupele nu trimit pe un banc de test; registrul TRACK_SCENES nu s-a tasat.
run_step "Quick Race: piste de lansare, fara bancuri de test" quick_race.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeQuickRace.tscn
# Pauza (dec 2026): RESTART si MENU cer confirmare; CANCEL/ESC intorc la lista,
# „da" emite o singura data, pauza redeschisa nu ramane pe intrebare.
run_step "Pauza: confirmare la RESTART / MENU" pause_confirm.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbePauseConfirm.tscn

# Recordurile, cariera si fantomele jucatorilor sunt cheiate pe TrackInfo.id,
# fara tabela de alias-uri: o pista fara .tres primeste id-ul dedus (`track25`)
# pe vecie, iar un id schimbat lasa save-urile vechi dormante (#720).
run_step "Id-uri de pista: explicite, unice, inghetate" track_ids.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeTrackIds.tscn

# Variantele GLB (nov 2026): ce o pista stinge cu `visible = false` pe copilul
# unei instante se si STERGE la pornire (WorldProp._prune_variants). Pe telefon
# suprascrierea nu s-a aplicat (12 oct 2026, ziduri dublate pe Okinawa). Toate
# pistele din joc + doua sabotaje care trebuie sa pice.
run_step "Variantele GLB stinse se sterg (telefonul nu le vede)" variants.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeVariants.tscn

# Decorul asezat pe solul de la generare ramane sub teren cand terenul creste
# dupa aceea: padurea Lerai ajunsese la 20-30 m sub peretele craterului.
run_step "Serengeti: niciun decor ingropat sub teren" decor_buried.log 'VERDICT:|PICAT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeDecorBuried.tscn -- --track=7 --no-batch
# Bonusul carierei (19 nov 2026, in locul provocarilor per pista): NO RETRY pe
# fiecare pista. Aruncarea si RESET-ul cerut pierd bonusul, repunerile automate
# nu; regula pe un Race real de cariera, maximul 64, bifa veche pastrata,
# textele de pe ecran si nimic in afara carierei. Fiecare contract are un
# --sabotaj=... care il pica.
run_step "Cariera: bonusul NO RETRY (aruncare, RESET, texte)" career_bonus.log 'VERDICT:' -- \
	--headless --fixed-fps 60 --path . res://tools/ProbeCareerBonus.tscn
# Torentul Fiordland (#493): fizica doar in puls + efect mic in CALM (sabotaj: --calm-zero pica).
run_step "Torent Fiordland: CALM simtit, SURGE mai dur" torrent_b.log 'REZULTAT FINAL' -- --headless --fixed-fps 60 --path . res://tools/ProbeFiordTorent.tscn -- --only=b

# Transfagarasan: oile se simt (timp pierdut fata de control, semnal `impact`, nu zid)
# si exista un urs dupa saritura peste parau, care nu arunca masina in aer (#603/#604).
run_step "Transfagarasan: oi si urs (hazarde animale)" tf_hazards.log 'VERDICT:' -- 	--headless --fixed-fps 60 --path . res://tools/ProbeTfHazards.tscn
# Conurile din tunel (road_works) se imprastie, nu sunt zid (#602).
run_step "Transfagarasan: conurile din tunel se imprastie" tf_cones.log 'VERDICT:' -- 	--headless --fixed-fps 60 --path . res://tools/ProbeBumpProps.tscn -- --track=21
# Decor lovibil, valul 1: jaloanele Fiordland (metadata per instanta + `max_height`) si
# chevroanele Serengeti (tabelul PROP_COLLISION) dorm pana sunt lovite, apoi se imprastie.
# `--min` e numarul de piese asezate: una cazuta tacut pe "hull" pica pasul.
run_step "Fiordland: jaloanele se imprastie" bump_fiord.log 'VERDICT:' -- 	--headless --fixed-fps 60 --path . res://tools/ProbeBumpProps.tscn -- --track=Track16 --min=47
run_step "Serengeti: chevroanele se imprastie" bump_ser.log 'VERDICT:' -- 	--headless --fixed-fps 60 --path . res://tools/ProbeBumpProps.tscn -- --track=Track14 --min=28
# Decor lovibil, valul 2: formele care se rostogolesc (`BumpProp` cu `shape`): butoiul si sfera
# ruleaza, se opresc pe panta lina, se duc la vale pe cea abrupta; conul e infasuratoare convexa.
run_step "Decor lovibil: piesele rotunde se rostogolesc" bump_roll.log 'VERDICT:' -- 	--headless --fixed-fps 60 --path . res://tools/ProbeBumpRoll.tscn
# Decor lovibil, valul 3: grupurile asezate pe marginea drumului din scenes/tracks/roadside/*.tres.
# Pe fiecare pista cu fisier: toate piesele au loc bun, dorm si nu se misca neatinse, niciuna pe
# carosabil, pista sub plafonul de corpuri.
run_step "Decor lovibil: grupurile de pe marginea drumului (toate pistele)" roadside.log 'VERDICT:' -- 	--headless --fixed-fps 60 --path . res://tools/ProbeRoadside.tscn -- --all

# Uneltele nu-si numesc pista cu un numar scris in cod (#718). Cu 18 piste, 12
# e indexul Monument Valley, dar scena Track12 e Chongqing; resolve_track_index
# da castig indexului, deci un literal incarca TACUT alta pista — 63 de unelte
# masurau asa. In cod: calea scenei sau TrackInfo.index_of_id(&"..."); pe linia
# de comanda: --track=Track12 / --track=chongqing (GameState.resolve_track_arg).
printf '%-58s ' "Unelte: nicio pista numita cu numar in cod (#718)"
track_literals=$(grep -rnE 'resolve_track_index\(\s*-?[0-9]|TRACK_SCENES\[\s*-?[0-9]' --include='*.gd' tools)
if [ -n "$track_literals" ]; then
	echo "PICA — pista ceruta cu numar literal:"
	echo "$track_literals" | head -20 | sed 's/^/    /'
	FAILED+=("Unelte: nicio pista numita cu numar in cod")
else
	echo "OK"
	PASSED+=("Unelte: nicio pista numita cu numar in cod")
fi

# Nivelurile AI (#682), partea scumpa, varianta scurta: o pista de drepte
# (Monument Valley) x 3 seed-uri x 5 profiluri = 15 curse reale, 5 in paralel
# (~5 min). Ordinea Bronz > Argint > Aur, fizica masinii neatinsa, repunerile
# lui Bronz sub plafon. Matricea lunga (3 piste x 16 seed-uri, ~75 min) e
# unealta: bash tools/ai_skill_gap.sh.
printf '%-58s ' "Niveluri AI: ecartul pe tur (Monument Valley, 3 seed-uri)"
t0=$SECONDS
AISKILL_DIR="$LOGS/ai_skill_gap" bash tools/ai_skill_gap.sh --short > "$LOGS/ai_skill_gap.log" 2>&1
gap_status=$?
if [ $gap_status -eq 0 ]; then
	echo "OK   ($((SECONDS - t0))s)"
	PASSED+=("Niveluri AI: ecartul pe tur")
else
	echo "PICA ($((SECONDS - t0))s) — vezi $LOGS/ai_skill_gap.log"
	FAILED+=("Niveluri AI: ecartul pe tur")
fi

echo
if [ ${#FAILED[@]} -eq 0 ]; then
	echo "VERIFICARE LOCALA: OK (${#PASSED[@]} pasi). Log-uri in $LOGS"
	exit 0
fi
echo "VERIFICARE LOCALA: ${#FAILED[@]} PASI PICA:"
for f in "${FAILED[@]}"; do echo "  - $f"; done
exit 1
