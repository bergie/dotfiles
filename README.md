# Unix dotfiles

These files contain the configuration for Unix development systems. The setup is mainly for Node.js and IoT development.

## Run with Docker

A multi-arch Docker image is available for this setup (linux/amd64, linux/arm64). To start it, run:

```shell
$ docker run -v ~/Projects:/projects -v workstation:/home/bergie -v ~/.ssh:/keys --name workstation --rm -it bergie/shell
```

### Update the container

```shell
$ docker volume rm workstation && docker volume create workstation
$ docker pull bergie/shell
```

### Requirements

- A terminal application (for example xterm or ghostty)
- Docker

## Install on the host

You can deploy these dotfiles in two ways:

### Option 1: Ansible (recommended, cross-platform)

An Ansible playbook is available. It installs the developer tools and deploys the dotfiles. It supports Linux, macOS, and Termux.

```bash
# Install the Ansible requirements
ansible-galaxy collection install -r requirements.yml

# Run the full setup (packages and dotfiles)
ansible-playbook -i localhost, -c local setup.yml
```

**Note for Termux users:** Set these environment variables before you run the commands (Android W^X restrictions):

```bash
export ANSIBLE_LOCAL_TEMP="$PREFIX/tmp/.ansible/tmp"
export ANSIBLE_REMOTE_TMP="$PREFIX/tmp/.ansible/tmp"
```

The fish config in Termux also sets these variables automatically.

### Option 2: GNU Stow (traditional)

Install stow for your operating system:

```term
$ sudo apt-get install stow # Debian derivatives
$ sudo pacman -S stow       # Arch
$ brew install stow         # macOS
$ pkg install stow          # Termux
```

The repository must be directly under the home directory. Then stow applies the correct paths.

Apply the configuration bundles that you want:

```term
$ stow fish                 # fish and tmux configuration
$ stow git                  # git configuration
$ stow nvim                 # neovim configuration
$ stow pi                   # pi coding agent configuration
```

For neovim, also get the plugins:

```term
$ git submodule update --init
```
