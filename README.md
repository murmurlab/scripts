[![Version](https://img.shields.io/badge/version-1.0.3--beta.2-blue)](murmurbox.bash)
[![English](https://img.shields.io/badge/language-English-blue)](README.md)
[![Türkçe](https://img.shields.io/badge/dil-T%C3%BCrk%C3%A7e-red)](README_TR.md)

```mathematica
Authors; murmur Feathea reepNao

888888b.                              .d8888b.  888888b.            8888888b.                   888   
888  "88b                            d88P  Y88b 888  "88b           888   Y88b                  888
888  .88P                                   888 888  .88P           888    888                  888
8888888K.   .d88b.  888d888 88888b.       .d88P 8888888K.   .d88b.  888   d88P .d88b.   .d88b.  888888 
888  "Y88b d88" 88b 888P"   888 "88b  .od888P"  888  "Y88b d8P  Y8b 8888888P" d88 "88b d88 "88b 888
888    888 888  888 888     888  888 d88P"      888    888 88888888 888 T88b  888  888 888  888 888
888   d88P Y88..88P 888     888  888 888"       888   d88P Y8b.     888  T88b Y88..88P Y88..88P Y88b.  
8888888P"   "Y88P"  888     888  888 888888888  8888888P"   "Y8888  888   T88b "Y88P"   "Y88P"   "Y888
```

<img src="https://github.com/user-attachments/assets/a0c209ab-0592-4053-bcf3-8214b3430205" 
    style="width: 100%; object-fit: cover;">

<!-- ![alt text](https://www.born2beroot.com/images/b2r.png "© born2beroot") -->

---

# murmurBOX scripts pack

![murmurBOX main menu](assets/menu.png)

## Installation / update

```bash
git clone https://github.com/murmurlab/scripts.git ~/.murmurbox ; bash ~/.murmurbox/murmurbox.bash
```

> [!NOTE]
> Run `bash ~/.murmurbox/murmurbox.bash` to open the menu.

### ~~Alternative installation~~

> [!WARNING]
> Currently not working; this installation method will be reworked later.

~~`curl -sSL https://raw.githubusercontent.com/murmurlab/scripts/master/murmurbox.bash |bash`~~

## Uninstallation

```bash
rm -fr ~/.murmurbox
```

---

## Features

### SSH server (`ss`)

Configures and starts an SSH server on Linux using a systemd user service, with
port `4444` as the default. Requires the OpenSSH server to be installed. This
module does not set up an SSH server on macOS.

From another computer, connect with:

```bash
ssh -p 4444 username@192.168.1.10
```

Replace `username` and `192.168.1.10` with the account name and IP address of the
computer running the server. That computer must be reachable on the SSH port.

For example, clone a repository over SSH:

```text
$ git clone ssh://murmur@k1m10s04.101example.com.tr:4444/home/murmur/sgoinfre/testrepo /tmp/test
Cloning into '/tmp/test'...
(murmur@k1m10s04.101example.com.tr) Password:
client_input_hostkeys: received duplicated ssh-rsa host key
pyenv: cannot rehash: /opt/pyenv/shims isn't writable
remote: Enumerating objects: 434, done.
remote: Counting objects: 100% (434/434), done.
remote: Compressing objects: 100% (181/181), done.
remote: Total 434 (delta 241), reused 431 (delta 240), pack-reused 0
Receiving objects: 100% (434/434), 425.32 KiB | 30.38 MiB/s, done.
Resolving deltas: 100% (241/241), done.
```

The source repository can be either a bare repository or a regular Git repository.

### Local Git repository (`vg`)

Creates an empty bare Git repository at `~/.vogsphere` to use as a Git remote.
Select `vg` on the host computer, then use `ss` to start its SSH server on Linux.
From another computer, clone the repository with:

```bash
GIT_SSH_COMMAND='ssh -p 4444' git clone username@192.168.1.10:.vogsphere project
```

Use the host computer's account name and IP address, as in the SSH example above.
The clone is saved in the local `project` directory. The repository is initially
empty; commits can be pushed to it from a working copy.

### Home backup (`b`)

Select `b` from the main menu to create a backup, preview what would be included,
or verify an existing archive. Choose the source, destination, exclusions, and
compression method before running the backup.

### NEW! web ftp explorer (canary) (`w`)

Similar to FTP Server opened from the web: LAN/WAN file manager
![alt text](assets/wfm.png "ss")

### dynamic goinfre

> [!CAUTION]
> Deprecated; this feature is no longer maintained.

### big file finder (`f`)

> Lists directories in the given directory with a size greater than the given size up to the given depth
>
> ![alt text](assets/bigsmoke.jpeg "© born2beroot")

### mac storage cleaner (`c`)

  program/command removes:

- the Trash contents.
- 42 caches from Library and Home directories.
- Chrome Caches.
- VSCode Caches and its workspaces cache storage.
- Social Media Apps Caches, like Slack and Discord.
- FileSystems which are located in browsers profiles directories, such as Chrome and Chromium.

https://github.com/ombhd/Cleaner_42

### recovery 42 disk (mount disk) (`i`)

> [!NOTE]
> Legacy feature, available only on macOS. Originally intended to address the 42 home disk login error: `Failed to find an iSCSI volume with the right name`.

### sleepwipe (`s`)

sleepwipe is an alternative to caffeinate that prevents the system from sleeping.

> [!NOTE]
> The command below is a usage example for demonstration purposes.

```bash
sleepwipe -t 60
```

[Source code](https://github.com/fleizean/sleepwipe)

### matrix (`m`)

> start bit matris view within sleepwipe

```text
  $>
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010...

```

### Murminette

Runs the Murminette tester for 42 projects, installing or updating its local files
before launching. For example, to test a libft project:

```bash
bash ~/.murmurbox/murmurbox.bash murminette libft /path/to/libft
```

Replace `/path/to/libft` with your project directory. The `5` → `f` menu entry
also sets up a Docker-based `murminette` command; that option requires Docker.

[Project repository](https://github.com/murmurlab/murminette)

### install brew (`1`)

> [!NOTE]
> Legacy installer for the Homebrew package manager.

### install valgrind (`v`)

> [!NOTE]
> Legacy installer that uses Homebrew to install Valgrind.

Valgrind is an open-source tool used for detecting memory errors and performance issues.

### libstdc++ setup for Apple Clang

> [!NOTE]
> Legacy script for macOS only.

[The setup script](modules/apple_clang12_gnulibstdcxx_abi_installer.bash) extracts
a supplied GCC ZIP archive and adds library paths and compiler/linker flags to
`~/.bash_profile` for using libstdc++ with Apple Clang. It is run separately from
the main menu.

### gnirehtet installer (`7`)

> [!WARNING]
> Use at your own risk. You are responsible for changes to your device and network settings.

  USB debugging must be enabled.

  The bridge is connected to the VPN as a VPN. The apk directly configures the VPN configuration (not only for VPN, but also for running adb forward and reverse commands required for communication between the adb on the server and the adb on the android).

  I do not want to write detailed usage because the program is explained in the repo below.

  The program is started in the last line of the script on the first installation. To run it again, just run the last line.

  USB debugging can also be done wirelessly, so the same things are valid for wireless.

  Multiple devices can be added to a single adb server. If you want to specify manually, gnirehtet [ip:port | serialid].

  This is just the setup script.

  It installs and runs Java without brew for the Java version of gnirehtet.

  The Rust version of gnirehtet is available in the brew repo, it takes about 30 minutes to run, excluding downloading, because it is about 650MB.

  It was taking a long time to compile Java with brew, so it is being installed quickly by downloading compiled source Java 8u331.

  The files downloaded by the script are adbtools java and the source of our program, which is the link below.

  https://github.com/Genymobile/gnirehtet

---

© [born2beroot](https://www.born2beroot.com/) · [GitHub](https://github.com/Born2beRoot) · [LinkedIn](https://www.linkedin.com/company/born2beroot/) · [admin@born2beroot.com](mailto:admin@born2beroot.com)
