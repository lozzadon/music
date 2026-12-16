# Music by flex — Releases

Public Linux releases and installer for **Music by flex** (`flex-music`), an Apple Music-inspired Cupertino desktop music player powered by YouTube Music's InnerTube API and `mpv`.

## Quick Install (Debian / Ubuntu)

```bash
curl -fsSL https://raw.githubusercontent.com/lozzadon/music/main/install.sh | bash
```

This automatically downloads the latest `amd64` `.deb` from [GitHub Releases](https://github.com/lozzadon/music/releases), verifies its `SHA256SUMS.txt` checksum, and installs `flex-music` along with runtime dependencies (`mpv`, GTK 3, and recommended `yt-dlp`) via `apt-get`.

### Install a Specific Version

```bash
curl -fsSL https://raw.githubusercontent.com/lozzadon/music/main/install.sh | bash -s -- --version v1.0.0
```

### Install from a Downloaded `.deb`

```bash
sudo apt-get install ./flex-music_1.0.0_amd64.deb
```

### Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/lozzadon/music/main/install.sh | bash -s -- --uninstall
# or:
sudo apt-get remove flex-music
```

## Launching

Open **Music by flex** from your desktop application menu or run:

```bash
flex_music
```
