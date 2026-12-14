# Imagini pentru "CURSA RAPIDA"

Un fisier per pista, cu numele SCENEI (nu al pistei):

| Pista        | Fisier         |
|--------------|----------------|
| Dunele       | `Track01.png`  |
| Okinawa      | `Track08.png`  |
| Alpii        | `Track09.png`  |
| Baikal       | `Track10.png`  |
| Stromboli    | `Track11.png`  |
| Chongqing    | `Track12.png`  |
| Cappadocia   | `Track13.png`  |
| Serengeti    | `Track14.png`  |
| Machu Picchu | `Track15.png`  |
| Fiordland    | `Track16.png`  |
| Jodhpur      | `Track17.jpg`  |
| Kyoto        | `Track18.jpg`  |
| Monument V.  | `Track19.jpg`  |
| Okinawa      | `Track20.jpg`  |
| Transfagarasan | `Track21.jpg` |
| Ha Long      | `Track22.jpg`  |
| Carrara      | `Track23.jpg`  |
| Angkor       | `Track24.jpg`  |
| San Francisco | `Track25.jpg` |

**De unde vin:** pozele sunt dioramele generate de dezvoltator pentru fiecare
pista, copiate neschimbate din brief (ex. `docs/track_briefs/img/halong_diorama_v1.jpg`
= `Track22.jpg`; Angkor = `angkor_diorama_v03.jpg`, San Francisco =
`docs/asset_briefs/img/sf_route/sf_diorama_v1.jpg`). O pista noua primeste
diorama ei, nu o randare din joc.

Se accepta si `.jpg` / `.webp`. Format recomandat: 16:9, ~960x540 (imaginea
e decupata "cover", deci marginile pot fi taiate usor). Cat timp fisierul
lipseste, cartonasul arata un placeholder cu calea asta.

Dupa ce adaugi imaginile, deschide editorul Godot o data (sau ruleaza
`--headless --import`) ca sa fie importate.

**Comite imaginea IMPREUNA cu `.import`-ul ei.** Build-ul de iOS se face pe
GitHub din checkout: o imagine care exista doar pe discul tau apare in joc pe
desktop, dar pe telefon cartonasul arata placeholder-ul. `tools/verify_local.sh`
pica daca gaseste assets necomise.
