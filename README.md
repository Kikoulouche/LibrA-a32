# LibrA — LineageOS 24.0 (Android 17) pour Samsung Galaxy A32 4G

**LibrA** est une ROM libre pour le **Samsung Galaxy A32 4G (SM-A325F, `a32`, MediaTek Helio G80 / mt6768)**, basée sur **LineageOS 24.0 (Android 17)** et sur les sources de l'organisation [samsung-mt6768-aosp](https://github.com/samsung-mt6768-aosp).

Elle corrige les problèmes qui empêchaient d'utiliser LineageOS 24 au quotidien sur ce téléphone : audio Bluetooth, données 4G, appels Bluetooth, double SIM, appareil photo, charge rapide… Elle est aussi durcie pour un usage réel : **SELinux en mode strict (enforcing)**, **signature privée (release-keys)**, aucun service Google.

> 🇬🇧 *LibrA is a LineageOS 24.0 (Android 17) build for the Galaxy A32 4G (SM-A325F). It fixes Bluetooth A2DP/HFP audio, IPv6-only mobile data (Bouygues), dual-SIM data switching, the camera (incl. ultra-wide), fast-charge reporting, ships SELinux enforcing, release-keys, no GApps, and privacy-friendly default servers. All changes are provided as patches in [`patches/`](patches).*

---

## Sommaire
- [Ce qui fonctionne](#-ce-qui-fonctionne)
- [Ce qui a été corrigé](#-ce-qui-a-été-corrigé-en-détail)
- [Confidentialité](#-confidentialité)
- [Sécurité](#-sécurité)
- [Installation](#-installation)
- [Mise à jour](#-mise-à-jour)
- [Limites connues](#-limites-connues)
- [Compiler soi-même](#-compiler-soi-même)
- [Contenu du dépôt](#-contenu-du-dépôt)
- [Remerciements et licences](#-remerciements-et-licences)

---

## ✅ Ce qui fonctionne
Testé sur un SM-A325F (vendor Samsung Android 13, `A325FXXSCDYB2`), opérateur Bouygues Telecom.

| Fonction | État |
|---|---|
| Appels, SMS, SIM 1 **et** SIM 2 (données sur l'une ou l'autre) | ✅ |
| **4G / données mobiles** (y compris réseaux IPv6-only) | ✅ |
| **VoLTE** (appels en 4G HD) | ✅ |
| **Bluetooth musique (A2DP)** | ✅ |
| **Appels en Bluetooth (HFP / SCO)**, bascule vers le haut-parleur | ✅ |
| **Appareil photo** : arrière, selfie, **grand-angle 0.6x**, vidéo, torche | ✅ |
| Wi-Fi, point d'accès, GPS / A-GPS | ✅ |
| NFC | ✅ |
| **Charge rapide** (affichée « Charge rapide ») | ✅ |
| **Limite de charge** (option dans *Paramètres → Batterie*, comme sur Pixel) | ✅ |
| Capteur de proximité (virtuel, via l'écran tactile) | ✅ |
| Double appui pour allumer l'écran | ✅ |
| Capteurs (rotation, luminosité automatique), vibreur, microSD | ✅ |
| SELinux **enforcing** | ✅ |
| Lecteur d'empreintes | ⚠️ non testé (écran du téléphone de test remplacé) |
| USB en mode recovery (`adb sideload`) | ❌ installer via microSD |

---

## 🔧 Ce qui a été corrigé (en détail)
Chaque correctif est un commit git, disponible dans [`patches/`](patches), avec le dossier du projet LineageOS concerné.

### 1. Audio Bluetooth (A2DP) : la musique « charge à l'infini »
- **Symptôme** : impossible d'écouter de la musique en Bluetooth. Le service `android.hardware.audio.service` plante en boucle (`length_error … "vector"` dans `BluetoothAudioPortAidl::UpdateSourceMetadata`).
- **Cause** : Android 17 a ajouté un champ `char codec_provenance[64]` à la structure `playback_track_metadata_v7`, qui passe de 272 à 336 octets. Le HAL audio MediaTek est un binaire d'Android 13, qui compte toujours 272 octets par piste (vérifié au désassembleur). Le nombre de pistes lu devient aberrant, d'où le plantage.
- **Correctif** : côté vendor (`__ANDROID_VENDOR__`), la structure garde l'ancienne disposition. La conversion AIDL ignore ce champ pour le code vendor.
- **Fichiers** : `system/media` (`audio.h`), `frameworks/av` (`AidlConversionNdk`).

### 2. Données mobiles 4G : connecté mais aucun accès à Internet
Deux bugs indépendants :
- **Framework** : le réseau cellulaire est créé tôt au démarrage et n'a jamais reçu la liste des applications autorisées. Les applis n'ont donc aucune route.
  **Correctif** : `ConnectivityService` applique la liste au passage à l'état CONNECTED (`packages/modules/Connectivity`).
- **Noyau** : sur le noyau 4.14, le rétroportage d'UDP GSO était incomplet. `ip6_setup_cork()` n'initialisait pas `gso_size`, donc **tout l'UDP en IPv6 échouait (EINVAL)**. Sur un réseau IPv6-only comme Bouygues, plus de DNS, donc plus d'Internet.
  **Correctif** : `net/ipv6/ip6_output.c` (`kernel/samsung/mt6768`).
- Mode réseau par défaut passé en **LTE/GSM/WCDMA** au lieu de 3G (`system.prop`).

### 3. Données sur la SIM 2
- **Symptôme** : impossible d'utiliser les données mobiles sur la SIM 2 (`SET_PREFERRED_DATA_MODEM` → `INTERNAL_ERR`).
- **Correctif** : nouvelle propriété `ro.telephony.use_allow_data_for_dds`, qui fait utiliser l'ancienne méthode `ALLOW_DATA` comprise par le modem MediaTek (`frameworks/opt/telephony`, `device/samsung/mt6768-common`).

### 4. Appels en Bluetooth (kit voiture, écouteurs)
- **Symptôme** : pas de son dans les écouteurs Bluetooth pendant un appel.
- **Cause** : la configuration audio ne déclarait pas les sorties Bluetooth SCO génériques.
- **Correctif** : ports « BT SCO » et « BT SCO Car Kit » et leurs routes ajoutés à `audio_policy_configuration.xml`.

### 5. Haut-parleur impossible pendant un appel Bluetooth
- **Cause** : le module VoLTE (PhhIms) prend la main sur le mode audio, et le framework ne trouvait alors plus le client prioritaire (Telecom).
- **Correctif** : `RouteSelectionStack` revient au dernier client privilégié actif quand le propriétaire du mode n'exprime aucune préférence (`frameworks/base`).

### 6. Appareil photo (et grand-angle 0.6x)
L'ancien fournisseur caméra Samsung (HIDL) ne fonctionnait plus sous Android 17. Il est remplacé par le **fournisseur caméra AIDL de LineageOS** (`hardware/samsung`), adapté au HAL MediaTek :
- disposition de `camera_module_t` propre à MediaTek (`set_torch_mode_strength` juste après `set_torch_mode`, champs réservés en fin de structure ; décalages vérifiés au désassembleur) ;
- usages mémoire 64 bits, champs `fps` et réservés Samsung remis à zéro, **identifiant de flux recopié là où le HAL MediaTek le lit (offset 0x68)** ;
- bibliothèque de compatibilité `libui` (accesseurs SMPTE 2094-50 absents des binaires Android 13) ;
- `libutils` : `incStrongRequireStrong()` toléré pour le code vendor ancien, qui démarrait des threads sans référence forte (`system/core`) ;
- seul le **grand-angle** est exposé comme caméra auxiliaire : un seul 0.6x et un seul 1x dans l'appli ;
- groupes Unix nécessaires au service, étiquette SELinux, et retrait de l'ancien fournisseur et de ses déclarations VINTF.

### 7. Charge rapide et limite de charge
- **Charge rapide** : le HAL santé MediaTek annonçait un courant max de 0. En charge rapide Samsung (AFC), LibrA annonce 9 V / 1,67 A, donc Android affiche « Charge rapide » (`hardware/mediatek`, classe `LibraHealth`).
- **Limite de charge** : le contrôle de charge LineageOS est activé via `batt_slate_mode`. L'option apparaît dans *Paramètres → Batterie*.

### 8. Sécurité SELinux en mode strict
- Démarrage sans `androidboot.selinux=permissive`.
- Politique complétée : nœuds sysfs de l'écran tactile (`sysfs_tsp`, pour la proximité, le double appui et les gestes), HAL santé LineageOS, caméra (`hal_mtk_bgs`), capteurs, noyau.
- Le HAL d'alimentation a reçu le groupe `radio` pour écrire `/sys/class/sec/tsp/cmd` sans `dac_override` (`hardware/lineage/interfaces`).
- Toutes les règles `neverallow` d'Android sont respectées.

### 9. Stabilité et autonomie
- Retrait du service NFC AIDL Samsung, qui **plantait toutes les 5 secondes** (symbole manquant dans le binaire vendor). Le NFC passe par le service HIDL, qui fonctionne.

### 10. Recovery
- `sys.usb.controller` défini dans le recovery. L'USB y reste capricieux : installer les zips depuis la microSD.

---

## 🔒 Confidentialité
- **Aucun service Google** (pas de GApps, pas de microG).
- Les serveurs par défaut d'Android, qui contactent Google, sont remplacés par des services neutres :

| Usage | Par défaut (AOSP) | LibrA |
|---|---|---|
| Test de connexion Wi-Fi / portail captif | `connectivitycheck.gstatic.com` | `connectivitycheck.grapheneos.network` |
| Heure (NTP) | `time.android.com` | `pool.ntp.org` |
| A-GPS (SUPL) | `supl.google.com` | `supl.grapheneos.org` (proxy) |

---

## 🛡️ Sécurité
- **SELinux enforcing**.
- **Build `release-keys`** : la ROM est signée avec une clé privée qui n'est **pas** publiée dans ce dépôt. Le recovery LibrA n'accepte que les mises à jour signées avec cette même clé.
- **Ce dépôt ne contient aucune clé.** Si vous compilez vous-même, générez **vos propres clés** (voir [Compiler soi-même](#-compiler-soi-même)) ; sinon le build utilise les clés de test publiques d'AOSP, qui ne protègent rien.
- Vérifiez toujours l'empreinte SHA-256 des fichiers téléchargés (`SHA256.txt` dans la release).

---

## 📲 Installation
> ⚠️ **L'installation efface toutes les données du téléphone.** Sauvegardez d'abord ce qui compte. Le déverrouillage du bootloader efface aussi tout et fait perdre Knox définitivement.

### Pré-requis
- Bootloader **déverrouillé** (*Options pour les développeurs → Déverrouillage OEM*, puis mode Download → appui long sur Volume +).
- Firmware Samsung **Android 13**, binaire **C** (par exemple `A325FXXSCDYB2`). Ne jamais flasher un firmware de binaire inférieur.
- [Odin](https://samfw.com/Odin) sous Windows, une **microSD**.

### Étapes
1. Téléchargez depuis la [page des releases](../../releases) le zip de la ROM, `LibrA-recovery-vbmeta-AP.tar` et `SHA256.txt`, puis vérifiez les empreintes.
2. **Recovery** : téléphone éteint, maintenez **Volume + et Volume −** et branchez l'USB, puis **Volume +** pour le mode Download.
   Dans Odin : **AP** → `LibrA-recovery-vbmeta-AP.tar` (laissez BL, CP et CSC vides), onglet *Options* → **décochez « Auto Reboot »** → **Start**.
3. Après le **PASS** : maintenez **Volume − et Power** jusqu'à l'extinction, puis **immédiatement Volume + et Power** jusqu'au logo. Vous arrivez sur le recovery LineageOS. Si One UI démarre à la place, recommencez l'étape 2.
4. Copiez le zip de la ROM **à la racine de la microSD**.
5. Recovery → **Factory reset → Format data / factory reset**.
6. **Apply update → Choose from SD card** → le zip.
7. **Reboot system now**. Le premier démarrage prend 3 à 5 minutes.

---

## 🔄 Mise à jour
Pour une nouvelle version signée avec la même clé : recovery → **Apply update → Choose from SD card**, **sans** Format data.

Passer d'une ROM signée avec d'autres clés (une autre LineageOS, ou un build de test) vers LibrA demande un **Format data**.

---

## ⚠️ Limites connues
- **Bouton rouge pendant un appel** : la « proximité » de l'A32 utilise l'écran tactile, qui peut détecter le doigt qui approche et éteindre l'écran. Raccrochez via la notification ou activez *Accessibilité → Le bouton Marche/Arrêt raccroche*.
- **VoLTE** (PhhIms) : juste après un appel, la reconnexion IMS peut faire passer un appel suivant en 3G (H+). Ça se rétablit tout seul.
- Le **bootloader déverrouillé** affiche un avertissement au démarrage, et Verified Boot (AVB) est désactivé (`vbmeta` sans vérification), comme pour toute ROM custom Samsung.
- Le **correctif de sécurité vendor** (blobs Samsung/MediaTek) reste celui du dernier firmware Samsung (Android 13) ; seule la partie Android est à jour.
- Les applications bancaires vérifiant l'intégrité forte (Play Integrity) ne fonctionneront pas.

---

## 🛠️ Compiler soi-même
Il faut environ 400 Go d'espace disque, 32 Go de RAM (plus 32 Go de swap recommandés) et Ubuntu ou équivalent, avec [les paquets de compilation LineageOS](https://wiki.lineageos.org/devices/a32/build).

```bash
mkdir -p ~/android/lineage && cd ~/android/lineage
repo init -u https://github.com/LineageOS/android.git -b lineage-24.0 --git-lfs --depth=1
mkdir -p .repo/local_manifests
cp /chemin/vers/LibrA/local_manifests/libra.xml .repo/local_manifests/
repo sync -c -j8 --no-tags --no-clone-bundle
(cd packages/apps/PhhIms && git submodule update --init --recursive)

# appliquer les correctifs LibrA
bash /chemin/vers/LibrA/scripts/apply-patches.sh ~/android/lineage
```
> `local_manifests/snapshot-complet.xml` fige **toutes** les révisions utilisées pour la release : copiez-le à la place du manifeste par défaut pour reproduire exactement le même arbre de sources.

### Vos propres clés de signature (fortement recommandé)
```bash
subject='/C=FR/ST=France/L=Ville/O=MaROM/OU=MaROM/CN=MaROM'
mkdir -p ~/.android-certs
for k in bluetooth media networkstack nfc platform releasekey sdk_sandbox shared testkey; do
  ./development/tools/make_key ~/.android-certs/$k "$subject"
done
mkdir -p vendor/lineage-priv/keys && ln -s ~/.android-certs/* vendor/lineage-priv/keys/
cat > vendor/lineage-priv/keys/keys.mk <<'EOF'
PRODUCT_DEFAULT_DEV_CERTIFICATE := vendor/lineage-priv/keys/releasekey
PRODUCT_EXTRA_RECOVERY_KEYS :=
EOF
```
⚠️ **Sauvegardez `~/.android-certs` hors du PC et ne le publiez jamais** : c'est la seule chose qui permet de mettre à jour vos téléphones sans tout effacer.

### Compiler
```bash
bash /chemin/vers/LibrA/scripts/build.sh ~/android/lineage
# résultat : out/target/product/a32/lineage-24.0-*-UNOFFICIAL-LibrA-a32.zip
```

---

## 📁 Contenu du dépôt
| Dossier | Contenu |
|---|---|
| [`patches/`](patches) | Tous les correctifs LibrA, au format `git format-patch`, rangés par projet (`device_samsung_a32` = `device/samsung/a32`, etc.). |
| [`local_manifests/libra.xml`](local_manifests/libra.xml) | Dépôts spécifiques à l'A32 à ajouter au manifeste LineageOS. |
| [`local_manifests/snapshot-complet.xml`](local_manifests/snapshot-complet.xml) | Révisions exactes de tous les projets utilisés (base des correctifs). |
| [`scripts/apply-patches.sh`](scripts/apply-patches.sh) | Applique les correctifs sur un arbre synchronisé. |
| [`scripts/build.sh`](scripts/build.sh) | Lance la compilation. |

Les fichiers binaires (zip de la ROM, recovery) sont dans les [releases](../../releases).

---

## 🙏 Remerciements et licences
- [LineageOS](https://lineageos.org) et [AOSP](https://source.android.com).
- [samsung-mt6768-aosp](https://github.com/samsung-mt6768-aosp) et **vigus** pour les trees du device, du noyau et du vendor de l'A32.
- [PhhIms](https://github.com/samsung-mt6768-aosp/packages_apps_PhhIms) (phhusson) pour la VoLTE.
- [GrapheneOS](https://grapheneos.org) pour les serveurs de test de connexion et le proxy SUPL.

Chaque correctif garde la licence du projet qu'il modifie : **Apache 2.0** pour Android et LineageOS, **GPL-2.0** pour le noyau Linux. Les binaires propriétaires Samsung/MediaTek ne sont pas distribués dans ce dépôt ; ils proviennent des dépôts vendor de samsung-mt6768-aosp.

Aucune garantie : vous flashez à vos risques et périls.
