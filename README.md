# tp-arm64-busybox

Distribution Linux minimale pour l'architecture ARM64 (aarch64), construite à partir des sources officielles du noyau Linux, de BusyBox et de PHP, sans Buildroot ni Yocto. Le système démarre d'abord dans une machine virtuelle QEMU générique (`virt`), puis sur un Raspberry Pi 3B émulé par QEMU. Dans les deux cas, il sert une page PHP dynamique sur le réseau.

Projet de Farouk Attouman, formation administration système et cybersécurité (Bac+3), La Plateforme, Marseille, novembre et décembre 2026.

Je n'avais pas de Raspberry Pi : toute la partie Raspberry Pi a été faite avec la machine `raspi3b` de QEMU. L'image de carte SD est construite pour un vrai Pi 3B, mais elle n'a pas été essayée sur du matériel réel.

## Versions utilisées

| Composant | Version | Source |
|---|---|---|
| Chaîne de compilation croisée | Bootlin aarch64 musl stable 2026.08-1 (GCC 15.3.0, binutils 2.45.1) | toolchains.bootlin.com |
| Noyau pour QEMU `virt` | Linux 6.18.34 (branche longterm 6.18) | kernel.org |
| Noyau pour le Raspberry Pi | branche `rpi-6.18.y`, commit `7b0090ac2e6ef164e94320a1a8e1617f542510f7` du 11/12/2026, qui donne 6.18.67-v8+ | github.com/raspberrypi/linux |
| BusyBox | 1.38.0 | busybox.net |
| PHP | 8.5.10 | php.net |
| Machine de construction | Debian 13, dans une machine virtuelle VMware | |

Les versions sont fixées dans les scripts pour que n'importe qui obtienne le même système. Seul le noyau Raspberry Pi vient d'une branche Git, qui reçoit des correctifs chaque semaine : le numéro de commit ci-dessus est celui qui a servi.

## Contenu du dépôt

Le dépôt contient seulement la recette. Les sources téléchargées, les fichiers compilés, le rootfs, l'initramfs et l'image de la carte SD sont fabriqués par les scripts dans le dossier parent, `~/socleSysteme`, et ne sont pas versionnés.

Les scripts sont numérotés dans l'ordre où il faut les lancer.

| Script | Rôle |
|---|---|
| `00-preparation.sh` | Installe les paquets Debian et la chaîne de compilation Bootlin, puis ajoute son dossier `bin` au `PATH` |
| `01-noyau.sh` | Compile le noyau 6.18.34 (`defconfig` arm64, VirtIO réseau activé) |
| `02-busybox.sh` | Compile BusyBox 1.38.0 en statique |
| `03-php.sh` | Compile `php-cgi` 8.5.10 en statique, avec toutes les extensions optionnelles désactivées |
| `04-rootfs.sh` | Construit l'arborescence de la cible dans `rootfs/` et y copie les fichiers de configuration |
| `05-initramfs.sh` | Emballe `rootfs/` en `initramfs.cpio.gz` pour la machine `virt` |
| `06-qemu.sh` | Démarre la machine `virt` avec l'initramfs |
| `07-noyau-rpi.sh` | Compile le noyau Raspberry Pi et ses Device Trees |
| `08-carte-sd.sh` | Fabrique l'image `carte-sd.img` à trois partitions |
| `09-qemu-rpi.sh` | Démarre le Raspberry Pi 3B émulé sur cette image |

Les autres fichiers sont copiés sur la cible.

| Fichier | Place sur la cible | Rôle |
|---|---|---|
| `init` | `/init` | Premier programme lancé par le noyau (PID 1) |
| `passwd`, `group` | `/etc/` | Déclarent `root` et l'utilisateur non privilégié `www` |
| `httpd.conf` | `/etc/httpd.conf` | Fait passer les fichiers `.php` par `/usr/bin/php-cgi` |
| `php.ini` | `/etc/php.ini` | Durcit PHP et règle le fuseau horaire |
| `index.php` | `/var/www/index.php` | La page servie (date, adresse du visiteur, version de PHP, architecture) |
| `udhcpc.script` | `/etc/udhcpc.script` | Applique le bail DHCP : adresse, route, serveurs DNS |
| `config.txt` | partition de démarrage | Lu par le firmware d'un vrai Pi |
| `cmdline.txt` | partition de démarrage | Paramètres du noyau pour un vrai Pi |

## Prérequis

Une Debian 13 et un compte utilisateur ordinaire qui a le droit d'utiliser `sudo`. Les compilations se font en simple utilisateur. `sudo` ne sert qu'à installer les paquets et, dans `08-carte-sd.sh`, à manipuler les partitions de l'image.

Paquets nécessaires : `build-essential bc bison flex libssl-dev libelf-dev cpio wget xz-utils bzip2 git file qemu-system-arm qemu-user dosfstools fdisk device-tree-compiler netcat-openbsd`.

Il faut plusieurs Go de place libre : deux arbres de sources du noyau compilés, BusyBox et PHP.

Les scripts utilisent des chemins qui partent de `~/socleSysteme`. Le dépôt doit donc être cloné dans `~/socleSysteme/scripts` :

```sh
mkdir -p ~/socleSysteme
git clone https://github.com/Farouk-attouman/tp-arm64-busybox.git ~/socleSysteme/scripts
cd ~/socleSysteme/scripts
```

## Construction

```sh
./00-preparation.sh
source ~/.bashrc
./01-noyau.sh
./02-busybox.sh
./03-php.sh
./04-rootfs.sh
./05-initramfs.sh
./07-noyau-rpi.sh
./08-carte-sd.sh
```

`01-noyau.sh` et `07-noyau-rpi.sh` prennent chacun entre 30 et 60 minutes. Ils compilent avec `-j4`, ce qui charge moins le processeur qu'avec tous les cœurs : une première tentative avait éteint la machine en pleine compilation.

`08-carte-sd.sh` recrée l'image à chaque lancement. Les journaux enregistrés sur la carte sont alors perdus.

## Démarrage

### Machine `virt`

```sh
./06-qemu.sh
```

La page est ensuite accessible depuis la Debian à l'adresse `http://127.0.0.1:8080/index.php`, ou depuis une autre machine à `http://<adresse de la Debian>:8080/index.php`. QEMU redirige le port 8080 de la Debian vers le port 80 de la machine virtuelle, et c'est le seul port ouvert vers elle.

### Raspberry Pi 3B émulé

Pour recevoir les journaux du Pi sur la Debian, il faut lancer le récepteur avant de démarrer le Pi, dans un autre terminal :

```sh
nc.openbsd -lku 127.0.0.1 5514 | tee -a ~/socleSysteme/journal-distant.log
```

Puis :

```sh
./09-qemu-rpi.sh
```

Le démarrage est nettement plus lent que celui de la machine `virt`, parce que QEMU émule les quatre cœurs du Pi sans accélération matérielle. Tout ce qui s'affiche sur la console est aussi enregistré dans `~/socleSysteme/demarrage-pi.log`. La page est accessible à la même adresse que pour la machine `virt`.

Dans les deux cas, on quitte QEMU avec Ctrl+A puis X.

## Séquence de démarrage

### Sur la machine `virt`

1. QEMU place en mémoire le noyau (`Image`) et l'initramfs (`initramfs.cpio.gz`). Il fabrique lui-même le Device Tree qui décrit le matériel virtuel et le transmet au noyau.
2. Le noyau initialise le processeur, la mémoire et les pilotes, dont celui de la carte réseau VirtIO.
3. Il décompresse l'initramfs en RAM. Ce contenu devient la racine `/`.
4. Il lance `/init`. Le journal affiche alors `Run /init as init process`.

Tout le système vit en RAM et repart propre à chaque démarrage.

### Sur un vrai Raspberry Pi 3B

1. C'est le processeur graphique qui démarre en premier, pas le processeur ARM. Il lit la première partition de la carte SD, en FAT32, et y charge son firmware.
2. Le firmware lit `config.txt` : démarrage en 64 bits, noyau `kernel8.img`, port série activé, overlay `disable-bt`.
3. Il charge `kernel8.img` et `bcm2710-rpi-3-b.dtb`, applique l'overlay `overlays/disable-bt.dtbo`, lit `cmdline.txt`, puis démarre le processeur ARM.
4. Le noyau attend que la carte SD soit détectée (`rootwait`), puis monte la deuxième partition, en ext4, comme racine `/`. Faute de paramètre `rw`, elle est montée en lecture seule.
5. Il lance `/init` (`init=/init`). Sans ce paramètre, il chercherait `/sbin/init`, qui est celui de BusyBox.

### Sous QEMU `raspi3b`

QEMU émule le processeur et les périphériques du Pi, mais pas le firmware du processeur graphique. Les étapes 1 à 3 sont donc remplacées par les options de `09-qemu-rpi.sh` : `-kernel` pour le noyau, `-dtb` pour le Device Tree et `-append` pour les paramètres. QEMU ignore `config.txt` et `cmdline.txt`.

Le Device Tree passé à QEMU, `rpi3-qemu.dtb`, est fabriqué par `08-carte-sd.sh` avec `fdtoverlay` : c'est le `.dtb` d'origine, avec l'overlay `disable-bt` déjà appliqué. Sans lui, le port série PL011 reste attribué à la puce Bluetooth, le mini UART ne fonctionne pas sous QEMU (son horloge, qu'il demande au firmware, vaut zéro), et le système n'a plus de console. La console est déclarée comme `ttyAMA0` au lieu de `serial0`, parce que c'est le firmware qui traduit `serial0` sur un vrai Pi.

La carte réseau est une carte USB émulée (`usb-net`). Le noyau la nomme `usb0`, alors qu'un vrai Pi 3B a une carte `eth0`.

### Ce que fait `/init`

Le même fichier `/init` sert pour les deux cibles. Dans l'ordre :

1. Il monte `/proc`, `/sys` et `/dev` (devtmpfs).
2. Il monte un tmpfs de 1 Mo sur `/tmp`, avec les options `nosuid`, `nodev` et `noexec`. C'est le seul endroit inscriptible en RAM.
3. Il monte la troisième partition de la carte SD sur `/var/log`, avec les mêmes options. Si elle n'existe pas, comme sur la machine `virt`, il met un tmpfs à la place.
4. Il donne le nom `rpi-arm64` à la machine, puis lance `syslogd` et `klogd`. Les journaux vont dans `/var/log/messages` (rotation à 200 Ko, trois anciens fichiers gardés), et une copie part en UDP vers `10.0.2.2:5514`, c'est-à-dire la Debian vue depuis QEMU.
5. Il essaie d'ouvrir `/dev/console` dans un sous-shell. S'il y arrive, il y branche son entrée et ses sorties. Sinon, il continue sans console au lieu de s'arrêter, ce qui provoquerait un Kernel Panic.
6. Il allume l'interface `lo`.
7. Il attend jusqu'à 10 secondes que `eth0` ou `usb0` apparaisse. La carte réseau du Pi est sur le bus USB et apparaît environ une seconde et demie après le lancement de `/init`.
8. Il lance `udhcpc` sur la carte trouvée. Le bail est appliqué par `/etc/udhcpc.script`, qui écrit aussi les serveurs DNS dans `/tmp/resolv.conf` (`/etc/resolv.conf` est un lien vers ce fichier, la racine étant en lecture seule).
9. Il lance `ntpd` vers `pool.ntp.org`. Le Pi n'a pas d'horloge matérielle et démarre au 1er janvier 1970 jusqu'à ce que `ntpd` ait corrigé l'heure.
10. Il lance `httpd` dans une boucle qui le relance s'il s'arrête. `httpd` ouvre le port 80 en root, puis devient l'utilisateur `www`. Son journal d'accès passe par `logger -t httpd`.
11. Il lance un shell BusyBox dans une boucle. Un `exit` relance un shell au lieu de terminer `/init`, ce qui provoquerait un Kernel Panic.

## La carte SD

`carte-sd.img` fait 256 Mo, parce que QEMU exige qu'une carte SD émulée ait une taille en puissance de 2. Elle a une table de partitions MBR et trois partitions.

La première, de 64 Mo en FAT32 (nom `BOOT`), contient `kernel8.img`, `bcm2710-rpi-3-b.dtb`, `overlays/disable-bt.dtbo`, `config.txt` et `cmdline.txt`. Elle est en FAT parce que le firmware du Pi ne sait lire que ce format.

La deuxième, de 128 Mo en ext4 (nom `rootfs`), contient une copie de `rootfs/`, avec les liens symboliques et les droits conservés. Tous les fichiers appartiennent à root. Les binaires sont ceux de la machine `virt`, sans recompilation : leurs empreintes `sha256sum` sont identiques.

La troisième, qui occupe le reste en ext4 (nom `logs`), reçoit les journaux. C'est la seule partition montée en écriture.

Pour un vrai Pi 3B, il faudrait encore ajouter à la première partition les fichiers du firmware (`bootcode.bin`, `start.elf` et `fixup.dat`, dans le dossier `boot` du dépôt github.com/raspberrypi/firmware), puis copier l'image octet par octet sur une carte, avec `dd` ou Raspberry Pi Imager.

## Vérifications

Sur la Debian :

```sh
file ~/socleSysteme/rootfs/bin/busybox ~/socleSysteme/rootfs/usr/bin/php-cgi
find ~/socleSysteme/rootfs ! -type l -perm -g+w
wget -O- http://127.0.0.1:8080/index.php
```

La première commande doit indiquer `ARM aarch64` et `statically linked` pour les deux binaires. La deuxième ne doit rien afficher (aucun fichier de la cible n'est modifiable par son groupe). La troisième doit afficher la page, avec `aarch64`.

Sur la cible :

```sh
ps | grep -E "httpd|udhcpc|ntpd|syslogd"
mount
touch /test
su -s /bin/sh www -c "echo test > /var/www/index.php"
```

`httpd` doit tourner sous l'utilisateur `www`. Sur le Pi, `mount` doit montrer la racine en `ro` et `/var/log` en `rw,nosuid,nodev,noexec`, et `touch /test` doit échouer avec `Read-only file system`. Sur la machine `virt`, la racine est en RAM et `touch` réussit. Sur les deux machines, la dernière commande doit échouer avec `Permission denied`.

## Choix de sécurité

Les binaires sont statiques. La cible n'a ni `/lib` ni bibliothèque partagée qu'on pourrait remplacer, et le même BusyBox et le même PHP tournent sur les deux machines. En contrepartie, une faille dans musl obligerait à tout recompiler.

Il n'y a pas de gestionnaire de paquets sur la cible. Elle contient seulement ce que les scripts y mettent, et on ne peut rien y installer. Une mise à jour passe par une reconstruction de l'image.

La racine est en lecture seule sur le Pi, et en RAM sur la machine `virt`. Seuls `/tmp` (en RAM) et `/var/log` (partition 3) sont inscriptibles, sans exécution possible.

PHP est compilé avec `--disable-all` : `php-cgi -m` ne liste plus que treize modules, dont `Core`, `date`, `pcre` et `standard`. Le JIT d'OPcache et celui de PCRE sont désactivés, si bien qu'aucune zone mémoire n'est à la fois inscriptible et exécutable. `php.ini` masque la version de PHP (`expose_php = Off`), n'affiche pas les erreurs aux visiteurs et interdit l'ouverture d'URL distantes (`allow_url_fopen = Off`).

`httpd` et `php-cgi` tournent sous `www`, qui n'a pas de shell (`/bin/false`) ni de mot de passe utilisable. Les fichiers du site appartiennent à root en `644` : `www` peut les lire et ne peut pas les modifier. `/var/www` ne contient que `index.php` et il n'y a pas de dossier `cgi-bin`. Les requêtes vers `/cgi-bin/php-cgi` reçoivent une erreur 404, et celles qui contiennent `../` une erreur 400.

Côté réseau, la machine virtuelle est derrière le NAT de QEMU, et un seul port est redirigé (8080 vers 80). Le Bluetooth est désactivé sur le Pi, ce qui retire une radio dont un serveur web n'a pas besoin. Les pilotes dont le système a besoin (contrôleur USB, cartes réseau USB) sont intégrés au noyau (`=y`), et la cible n'a pas de `/lib/modules`. Le support des modules reste pourtant actif dans le noyau : le désactiver (`CONFIG_MODULES=n`) empêcherait un attaquant devenu root d'y charger son propre code.

Les journaux sont copiés sur une autre machine au moment où ils sont écrits. Un attaquant qui deviendrait root sur le Pi pourrait effacer le journal local, mais pas les lignes déjà parties.

## Limites connues

Le serveur `httpd` de BusyBox n'a pas de HTTPS : tout circule en clair. Il ne gère qu'un site et lance un processus par requête. Il ne transmet pas la variable `REDIRECT_STATUS` à PHP, d'où `cgi.force_redirect = 0` dans `php.ini`. Ce réglage est sans risque ici parce que `php-cgi` est en dehors de la racine web et ne peut être atteint que par la règle `*.php` de `httpd.conf`. Il ne sert pas non plus `index.php` par défaut : il faut taper `/index.php` dans l'adresse. Ce serveur convient sur un réseau interne de confiance, mais pas pour une exposition sur Internet sans un serveur TLS placé devant.

Le journal distant passe en UDP, sans chiffrement ni authentification. Une ligne perdue ne provoque aucune erreur, et n'importe qui sur le réseau peut lire les journaux ou en envoyer de faux. En production, il faudrait syslog sur TCP avec TLS, ce que le `syslogd` de BusyBox ne sait pas faire.

Les premières lignes de chaque démarrage sont datées de 1970, tant que `ntpd` n'a pas corrigé l'heure. On ne peut donc pas classer les démarrages par leur date.

Sous QEMU `raspi3b`, le mini UART, les GPIO gérées par le firmware (LED d'activité) et le Wi-Fi ne fonctionnent pas. Le journal du noyau contient des messages d'erreur à leur sujet, qui sont sans conséquence pour le reste du système.
