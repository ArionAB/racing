# Cappadocia, grota v2: kit de perete fațetat cu straturi (F3 pilot)

Cerut de dezvoltator pe 13 dec 2026, cu referința
`docs/asset_briefs/img/capp_grota_v2/ref_chatgpt.png` („aș vrea pereții grotei să
arate așa, inclusiv celelalte detalii”). Starea de acum, din aceeași poziție:
`docs/asset_briefs/img/capp_grota_v2/acum_gat_0717.png`.

## 0. Ce face referința să arate așa (și ce NU)

- **Piatră low-poly fațetată, rotunjită**: pereți care se umflă și se retrag în
  fațete mari (0,5-1,5 m), muchii dure, umbrire plată pe fiecare fațetă.
- **Straturi orizontale de culoare**: benzi de 0,6-1,3 m, alternanță de portocaliu
  cald deschis și brun-roșcat închis, ușor ondulate, continue de-a lungul
  peretelui și pe boltă. **Banda e culoare (slot de paletă), nu volum** — o bandă
  nu iese din siluetă (lecția `uchisar_castle`: benzile-lespezi au ieșit pagodă).
- **Boltă**: peretele urcă aproape vertical ~5 m, apoi se curbează spre creasta
  de deasupra drumului. Tavanul e fațetat și el, cu aceleași benzi.
- **Nișe arcuite** în perete, cu prag plat, ulcior în ele, interior mai închis.
- **Bolovani fațetați** la piciorul peretelui; un ulcior de lut cu bandă zigzag.
- **Buiandrug de lemn** peste poarta cu roata de piatră.
- **FĂRĂ granulație / zgomot / textură procedurală.** Decizia dezvoltatorului din
  17 nov 2026: stratul de detaliu pe obiecte e stins și nu se readuce. Tot
  detaliul vine din formă, sloturi de paletă și AO/tentă în vertex colors.

## 1. Contractul de pipeline (același ca restul kitului)

- Script nou: `tools/blender/build_cappadocia_grota.py`, rulat cu
  `D:/Blender/blender.exe --background --factory-startup --python tools/blender/run_build.py -- build_cappadocia_grota.py`.
  Șablon de citit: `tools/blender/build_cappadocia_underground.py` (constante de
  AO pentru subteran, `export_glb`, `bake_ao`, sloturi din `dio_lib`).
- Ieșire: **fișiere noi** în `assets/models/cappadocia/grota/` (nimic existent
  nu se suprascrie; nimic nu le încarcă încă, deci sunt inerte).
- Culoare DOAR din atlasul de paletă: UV pe centrul slotului, AO + tentă în vertex
  colors. Niciun material/texturi proprii. Zero sloturi noi.
- Scară metrică. Fațete: normale dure (fiecare față își are vertecșii ei sau muchii
  sharp + auto-smooth oprit), ca piatra să citească fațetat și în Godot.
- Verificare: `tools/blender/verify_glb.py` (sau ce folosește
  `tools/blender/verify_cappadocia.sh`) pe fiecare GLB — sloturi legale, origine,
  tris. Planșă de randare: `tools/blender/preview_cappadocia_grota.py`, randată
  din GLB-urile EXPORTATE, cu un ansamblu de culoar (vezi §3) privit din poziția
  camerei de joc (~6 m deasupra drumului, 9 m în spate, privind înainte), PUSĂ
  LÂNGĂ referință. Randările trec prin lacătul comun:
  `until mkdir D:/GameDev/.render_lock 2>/dev/null; do sleep 5; done` ... `rmdir`.

## 2. Sloturi

Benzile stau pe sloturile pe care sala le are deja și pe care metadata zonei
(`racire = "2,4,10|0.26|#3E3A40"`) le răcește aditiv:

| rol | slot | nume în dio_lib/palette |
|---|---|---|
| bandă deschisă (portocaliu cald) | 2 | SAND_SHADOW (#955F28) |
| bandă închisă (brun-roșcat) | 4 | ROCK_DARK (#774C23) |
| bandă subțire de accent, rară | 10 | RUST |
| interior de nișă | 4 + AO adânc | |
| ulcior: corp / zigzag | 23 TILE_TERRACOTTA / 20 VOLCANIC_BLACK | |
| lemn buiandrug | 9 WOOD (sau 28, dacă e mai cald) | |

Verifică indicii în `scripts/palette.gd` înainte de a-i folosi; tabelul e după
memorie, sursa de adevăr e fișierul. Variația de valoare între fațete: tentă de
±8% în vertex color, aleatoare per fațetă (seed fix), peste AO.

Benzile se atribuie după **cota absolută Y în spațiul piesei**, cu aceeași funcție
de benzi în toate piesele de perete/boltă (ondulație lentă după X, amplitudine
~0,15 m), ca un perete și bolta de deasupra lui, și doi pereți vecini, să
continue aceleași dungi. Muchia dintre benzi trebuie să fie o linie curată: taie
geometria (bisect) pe marginile de bandă înainte de atribuire; altfel muchia iese
în dinți pe fațete.

## 3. Piesele

Convenție comună pentru pereți/boltă: **X = de-a lungul drumului, Y = sus,
+Z = spre axul drumului** (fața vizibilă privește +Z). Originea = punctul de la
piciorul feței, la cota drumului, în mijlocul modulului pe X. Generatorul din Godot
pune piesa cu originea pe linia piciorului peretelui și o rotește ca +Z să
privească axul.

| fișier | ce e | gabarit | tris max |
|---|---|---|---|
| `cave_wall_bay.glb` | perete plin, aproape vertical | X −2,15..+2,15 (4,0 m + 0,15 suprapunere pe fiecare parte); Y −1,0..5,2; fața umflată între Z −0,1 și +0,45, spatele la Z −2,0 | 700 |
| `cave_wall_niche.glb` | același perete cu o nișă arcuită | același gabarit; nișa: deschidere 1,5 m, prag plat la Y 0,55, arc până la Y 2,3, adâncime 0,9 m | 900 |
| `cave_vault_haunch.glb` | jumătate de boltă | X ca la perete; pornește la Y 4,6 cu Z −0,4 (în spatele feței peretelui, ca să acopere rostul) și urcă în curbă până la creasta Y 9,0 la Z +6,0, prelungită până la Z +6,4 (suprapunere cu jumătatea din față); grosime ~1,2 m (fața de sus închisă, nu se vede) | 600 |
| `cave_wall_block.glb` | bloc de închidere (frontoane la treptele de tavan, goluri) | 4 × 4 × 2 m, fața spre +Z, fațetat, cu benzi | 400 |
| `cave_boulder_a/b/c.glb` | bolovani fațetați la piciorul peretelui | 0,5 / 0,9 / 1,3 m, origine la bază, centrați | 120 fiecare |
| `cave_pot.glb` | ulcior de lut, singur | 0,65 m înălțime, gât îngust, bandă zigzag pictată pe umăr | 300 |
| `cave_timber_lintel.glb` | grindă de lemn peste poarta cu roata | 7,0 × 0,55 × 0,55 m, capete tăiate, origine la mijlocul feței de jos | 150 |

Detalii:
- **Bolta se va scala pe Z** de generator (semideschiderea reală e 2,6-8 m, nu 6),
  deci nu pune pe ea nimic care se strică întins: fațete mari, fără nișe.
- **Peretele NU se scalează** (nișele trebuie să rămână nișe). Coliziunea lui va
  fi „hull” (convex), deci fața poate avea umflături, dar fără scobituri adânci
  în afară de nișă (nișa se umple oricum în hull; e ok, e în perete).
- Bolta n-are coliziune (va primi `none` în Godot).
- Fața peretelui la piciorul ei (Y 0..0,4) iese puțin în afară, ca o talpă: acolo
  stau bolovanii; nicio parte a peretelui nu trece de Z +0,5.
- AO: adânc, ca restul subteranului (`AO_CAVE` din underground). Nișa: interior
  vizibil mai întunecat (AO + slot 4).

## 4. Ce predai

1. Scriptul de build + planșa (`preview_cappadocia_grota.py`), GLB-urile.
2. O randare a ansamblului de culoar (6 module pe fiecare parte, două cu nișă,
   bolta pe ambele părți, bolovani și două ulcioare), salvată ca
   `docs/asset_briefs/img/capp_grota_v2/kit_culoar.png`, plus foaia de piese
   `kit_piese.png`. Pune-le alături de referință și spune ce diferă încă.
3. Tabelul cu tris/sloturi per piesă (din verify).
4. Commit pe ramura `gfx/capp-grota-straturi`, cu pathspec (doar fișierele tale),
   fără push.
