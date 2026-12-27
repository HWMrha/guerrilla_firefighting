# Instalacija i podešavanje WSL-a

**Ubuntu 24.04 · 6 jezgara · 6 GB RAM · 3 GB swap · razvoj u C++-u iz VS Code-a**

Uputstvo pokriva instalaciju WSL2 sa Ubuntu-om 24.04, podešavanje resursa (jezgra, RAM, swap), povezivanje sa Visual Studio Code-om na Windows hostu, C++ razvojno okruženje i podešavanje Git-a.

> [!NOTE]
> Komande označene kao **PowerShell** izvršavaju se na Windows-u, a one označene kao **Ubuntu** unutar Linux terminala.

## Sadržaj

1. [Preduslovi](#1-preduslovi)
2. [Instalacija WSL-a sa Ubuntu 24.04](#2-instalacija-wsl-a-sa-ubuntu-2404)
3. [Podešavanje resursa: 6 jezgara, 6 GB RAM, 3 GB swap](#3-podešavanje-resursa-6-jezgara-6-gb-ram-3-gb-swap)
4. [VS Code na Windows hostu + WSL](#4-vs-code-na-windows-hostu--wsl)
5. [C++ alati unutar Ubuntu-a](#5-c-alati-unutar-ubuntu-a)
6. [VS Code ekstenzije za C++](#6-vs-code-ekstenzije-za-c)
7. [Brza provera cele postavke](#7-brza-provera-cele-postavke)
8. [Podešavanje Git korisnika](#8-podešavanje-git-korisnika)

---

## 1. Preduslovi

- Uključena virtuelizacija u BIOS/UEFI-ju (Intel VT-x ili AMD-V). Na većini novijih računara je već uključena.
- Oko 100 GB slobodnog prostora na disku za sistem, pakete i image.

---

## 2. Instalacija WSL-a sa Ubuntu 24.04

### Korak 1 — PowerShell kao administrator

Desni klik na Start meni → **Terminal (Admin)** ili **Windows PowerShell (Admin)**.

### Korak 2 — Instalacija

**PowerShell:**

```powershell
wsl --install
```

Da bi se distribucija izabrala eksplicitno (preporučeno, da ne bude zabune oko verzije):

```powershell
wsl --install -d Ubuntu-24.04
```

Lista svih dostupnih distribucija za instalaciju:

```powershell
wsl --list --online
```

### Korak 3 — Restart

Posle instalacije obavezno restartovati Windows, da bi se uključene funkcije (Virtual Machine Platform, WSL) aktivirale.

> [!TIP]
> Ponekad je restart potreban i pre instalacije eksplicitne distribucije.

### Korak 4 — Prvi start i nalog

Posle restarta pokrenuti **Ubuntu 24.04** iz Start menija. Sačekati raspakivanje, pa uneti korisničko ime i lozinku za Linux.

> [!NOTE]
> Lozinka se ne prikazuje dok se kuca — to je normalno. Ovaj nalog je odvojen od Windows naloga.

### Korak 5 — Provera verzije

**PowerShell:**

```powershell
wsl -l -v
```

U koloni `VERSION` treba da piše `2`. Ako piše `1`, prebaciti je:

```powershell
wsl --set-version Ubuntu-24.04 2
```

### Korak 6 — Ažuriranje Ubuntu-a

**Ubuntu:**

```bash
sudo apt update && sudo apt upgrade -y
```

---

## 3. Podešavanje resursa: 6 jezgara, 6 GB RAM, 3 GB swap

Umesto ručnog editovanja fajla, Microsoft sada preporučuje grafičku aplikaciju **WSL Settings**, koja dolazi uz noviji WSL i piše ista podešavanja u pozadini.

### Korak 1 — Otvoriti WSL Settings

U Start meniju ukucati „WSL Settings" i pokrenuti aplikaciju. Ako se ne pojavi, WSL je stariji — ažurirati ga iz PowerShell-a, pa pokušati ponovo:

```powershell
wsl --update
```

### Korak 2 — Podesiti vrednosti

U aplikaciji otvoriti odeljak sa memorijom i procesorima (nazivi polja mogu se malo razlikovati među verzijama) i postaviti:

| Podešavanje | Vrednost |
|---|---|
| Processors (broj procesora) | `6` |
| Memory (memorija VM-a) | `6GB` |
| Swap (swap prostor) | `3GB` |

Aplikacija prikazuje podrazumevane vrednosti i dozvoljene opcije, pa je teže pogrešiti nego pri ručnom kucanju. Sačuvati izmene (**Save/Apply**).

### Korak 3 — Primeniti

Da bi se nova podešavanja učitala, ugasiti WSL pa ga ponovo pokrenuti. Aplikacija obično ponudi restart; ako ne, iz PowerShell-a:

```powershell
wsl --shutdown
```

Zatim ponovo otvoriti Ubuntu.

### Korak 4 — Provera

**Ubuntu:**

```bash
nproc
free -h
```

`nproc` treba da prijavi `6`, a `free -h` oko 6 GB RAM-a i 3 GB swap-a.

### Šta aplikacija radi u pozadini

WSL Settings upisuje iste vrednosti u globalni fajl `.wslconfig` (`C:\Users\<tvoje_ime>\.wslconfig`), koji važi za sve distribucije. Ako aplikacija nije dostupna, isti efekat se postiže ručnim kreiranjem tog fajla:

```ini
[wsl2]
processors=6
memory=6GB
swap=3GB
```

> [!WARNING]
> Ovo ne treba mešati sa `/etc/wsl.conf`, koji stoji unutar Ubuntu-a i podešava samo tu distribuciju.

---

## 4. VS Code na Windows hostu + WSL

**Model rada:** Visual Studio Code se instalira na Windows, a kod i alati (kompajler, debugger) žive unutar Ubuntu-a. VS Code se preko ekstenzije povezuje na WSL i sav rad (build, debug, IntelliSense) izvršava u Linux-u, dok je interfejs na Windows-u.

### Korak 1 — Instalacija VS Code-a na Windows

Preuzeti i instalirati [Visual Studio Code](https://code.visualstudio.com/) za Windows. Tokom instalacije uključiti opciju **Add to PATH** (podrazumevano je uključena).

### Korak 2 — Ekstenzija za WSL

U VS Code-u otvoriti Extensions (`Ctrl+Shift+X`) i instalirati ceo paket **Remote Development** (`ms-vscode-remote.vscode-remote-extensionpack`), koji uz WSL nosi i podršku za SSH i kontejnere.

![Remote Development ekstenzija u VS Code-u](images/remote-development.png)

> [!NOTE]
> Ako se na vrhu prozora pojavi traka **Restricted Mode**, a ekstenzije prijavljuju da su isključene jer „workspace is not trusted", treba kliknuti **Manage** i izabrati **Trust**. Tek tada ekstenzije rade u tom folderu.

### Korak 3 — Otvaranje projekta u WSL-u

**Ubuntu**, u folderu projekta:

```bash
cd ~/projekat
code .
```

Prvi put će VS Code automatski instalirati svoj server unutar Ubuntu-a. Otvoriće se prozor gde u donjem levom uglu piše **WSL: Ubuntu-24.04** — to znači da je povezan na Linux.

> [!IMPORTANT]
> Kod držati unutar Linux fajl sistema (npr. `~/projekat`), a ne na `/mnt/c/...`. Pristup Windows disku iz WSL-a je znatno sporiji, što se najviše oseti pri build-u velikih projekata.

---

## 5. C++ alati unutar Ubuntu-a

Kompajler i prateći alati instaliraju se u Ubuntu-u (ne na Windows-u).

**Ubuntu:**

```bash
sudo apt update
sudo apt install -y build-essential gdb cmake ninja-build pkg-config
```

| Paket | Šta donosi |
|---|---|
| `build-essential` | g++, make i standardne biblioteke |
| `gdb` | debugger |
| `cmake`, `ninja-build` | build sistemi |
| `pkg-config` | pronalaženje biblioteka |

Provera:

```bash
g++ --version
cmake --version
gdb --version
```

---

## 6. VS Code ekstenzije za C++

Sve ekstenzije se instaliraju **u WSL-u** — kada je VS Code povezan na Ubuntu, na stranici ekstenzije stoji dugme **Install in WSL: Ubuntu-24.04**. Tek tada IntelliSense i debug rade sa Linux alatima.

### Obavezno

- **C/C++** (Microsoft, `ms-vscode.cpptools`) — IntelliSense, navigacija kroz kod i debugging preko gdb-a.
- **CMake Tools** (Microsoft, `ms-vscode.cmake-tools`) — konfiguracija, build i pokretanje CMake projekata iz VS Code-a.

### Preporučeno

- **C/C++ Extension Pack** (`ms-vscode.cpptools-extension-pack`) — objedinjuje C/C++, CMake Tools i CMake podršku u jednom paketu; najlakši način da se sve gore instalira odjednom.

  ![C/C++ Extension Pack u VS Code-u](images/cpp-extension-pack.png)

- **clangd** (`llvm-vs-code-extensions.vscode-clangd`) — alternativni, vrlo brz IntelliSense zasnovan na Clang-u. Ako se koristi, isključiti IntelliSense iz `ms-vscode.cpptools` da se ne sudaraju. Zahteva:
  ```bash
  sudo apt install -y clangd
  ```
- **CodeLLDB** (`vadimcn.vscode-lldb`) — LLDB debugger, alternativa gdb-u; koristan uz clang toolchain.

### Korisno uz to

- **Clang-Format** (Xaver Hellauer, `xaver.clang-format`) — automatsko formatiranje koda. Ekstenzija koristi `clang-format` alat, koji se instalira u Ubuntu-u:
  ```bash
  sudo apt install -y clang-format
  ```
  Za formatiranje pri svakom čuvanju fajla, u VS Code-u uključiti **Format on Save**, odnosno u `settings.json` dodati:
  ```json
  {
      "editor.formatOnSave": true
  }
  ```

  ![Clang-Format ekstenzija u VS Code-u](images/clang-format.png)

- **GitLens** (`eamodio.gitlens`) — prošireni Git prikaz, ako se koristi Git (a preporučuje se).

> [!NOTE]
> Na Windows-u ostaju instalirani samo VS Code i ekstenzija za WSL. Sve C++ ekstenzije, kompajler i debugger su unutar Ubuntu-a, pa se ništa od C++ alata ne instalira direktno na Windows.

---

## 7. Brza provera cele postavke

1. **Ubuntu:**
   ```bash
   mkdir -p ~/hello && cd ~/hello
   ```
2. Napraviti `main.cpp` sa jednostavnim programom, npr:
   ```cpp
   #include <iostream>

   int main() {
       std::cout << "Hello, WSL!" << std::endl;
       return 0;
   }
   ```
3. **Ubuntu:** `code .` — otvara VS Code povezan na WSL.
4. Instalirati **C/C++ Extension Pack** „in WSL" kada VS Code to ponudi.
5. Kompajlirati i pokrenuti:
   ```bash
   g++ -g main.cpp -o hello
   ./hello
   ```
6. Postaviti breakpoint i pritisnuti `F5` da se proveri da debugger (gdb) radi.

> [!TIP]
> Ako program radi i debugger staje na breakpoint-u, cela postavka (WSL + resursi + VS Code + C++) je ispravna.

---

## 8. Podešavanje Git korisnika

Git se podešava unutar Ubuntu-a, jer tamo žive kod i alati. Git podešavanja u WSL-u su odvojena od Git-a na Windows-u (ako je instaliran), pa ih treba uneti i ovde.

### Korak 1 — Instalacija Git-a

Na Ubuntu-u 24.04 Git je obično već instaliran. Provera, odnosno instalacija ako nedostaje:

```bash
git --version
sudo apt install -y git
```

### Korak 2 — Ime i e-mail

Ovi podaci se upisuju u svaki commit. E-mail treba da bude isti kao na GitHub/GitLab nalogu, da bi se commit-ovi povezali sa nalogom.

```bash
git config --global user.name "Ime Prezime"
git config --global user.email "tvoj@email.com"
```

### Korak 3 — Preporučena dodatna podešavanja

```bash
git config --global init.defaultBranch main
git config --global core.autocrlf input
git config --global core.editor "code --wait"
```

| Podešavanje | Značenje |
|---|---|
| `init.defaultBranch main` | naziv glavne grane za nove repozitorijume je `main` |
| `core.autocrlf input` | Windows završeci linija (CRLF) pretvaraju se u Linux (LF) pri commit-u, što sprečava lažne izmene u fajlovima |
| `core.editor "code --wait"` | VS Code se koristi za commit poruke i merge |

### Korak 4 — SSH ključ za GitHub/GitLab

Da se lozinka ne bi unosila pri svakom push-u, napraviti SSH ključ:

```bash
ssh-keygen -t ed25519 -C "tvoj@email.com"
```

Na pitanja pritisnuti Enter (podrazumevana lokacija). Passphrase je opcion. Zatim prikazati javni ključ:

```bash
cat ~/.ssh/id_ed25519.pub
```

Ceo ispis kopirati i dodati:

- **GitHub:** Settings → SSH and GPG keys → New SSH key
- **GitLab:** Preferences → SSH Keys

Provera veze:

```bash
ssh -T git@github.com
```

Pri prvom povezivanju odgovoriti `yes`. Poruka `Hi <korisnik>! You've successfully authenticated` znači da ključ radi.

> [!IMPORTANT]
> Repozitorijume klonirati preko SSH adrese (`git@github.com:korisnik/repo.git`), a ne HTTPS.

### Korak 5 — Provera

```bash
git config --global --list
```

Treba da se vide `user.name`, `user.email` i ostala podešavanja. Sva su upisana u fajl `~/.gitconfig` unutar Ubuntu-a.

> [!NOTE]
> VS Code povezan na WSL koristi ovaj Git iz Ubuntu-a. Source Control panel (`Ctrl+Shift+G`) i GitLens zato automatski koriste podešeno ime, e-mail i SSH ključ.
