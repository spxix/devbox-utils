#!/usr/bin/env bash
set -eo pipefail
umask 022

# 1. 检查配置文件
script_dir="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
repo_parent="$(CDPATH= cd -- "$script_dir/../.." && pwd -P)"
default_config_dir="${repo_parent%/}/.codex"
config_dir="${CODEX_HOME:-$default_config_dir}"
nvm_version="v0.40.8"
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"

for file in config.toml; do
    if [[ ! -f "$script_dir/$file" || ! -r "$script_dir/$file" ]]; then
        echo "缺少或无法读取：$script_dir/$file" >&2
        exit 1
    fi
done

read_toml_root_string() {
    local key="$1"
    local file="$2"
    awk -v key="$key" '
        /^[[:space:]]*\[/ { exit }
        $0 ~ "^[[:space:]]*" key "[[:space:]]*=" {
            sub("^[[:space:]]*" key "[[:space:]]*=[[:space:]]*", "")
            if (match($0, /^"[^"]*"/)) {
                print substr($0, RSTART + 1, RLENGTH - 2)
                exit
            }
            if (match($0, /^'\''[^'\'']*'\''/)) {
                print substr($0, RSTART + 1, RLENGTH - 2)
                exit
            }
            sub(/[[:space:]]*(#.*)?$/, "")
            print $0
            exit
        }
    ' "$file"
}

# 安装前展示当前模型配置，并确认模型与代理已就绪
default_model="$(read_toml_root_string "model" "$script_dir/config.toml")"
review_model="$(read_toml_root_string "review_model" "$script_dir/config.toml")"
echo "==> 当前配置模板：$script_dir/config.toml"
echo "    目标配置目录 (CODEX_HOME): $config_dir"
echo "    默认模型 (model): ${default_model:-未设置（跟随 Codex 官方默认）}"
if [[ -n "$review_model" ]]; then
    echo "    审查模型 (review_model): $review_model"
fi
echo "如需更换默认模型，请按 Ctrl+C 退出，修改 $script_dir/config.toml 后重新运行本脚本。"
echo ""
echo "运行前请先开启代理，并确保当前终端已配置代理环境变量。"
echo "确认模型配置无误且代理可用后，按回车继续安装；否则请按 Ctrl+C 退出。"
if ! read -r -p "已确认模型配置并开启代理，按回车继续：" </dev/tty; then
    echo "未收到确认，已取消安装。" >&2
    exit 1
fi

temp_dir="$(mktemp -d)"
trap 'rm -rf -- "$temp_dir"' EXIT

# 2. 安装或检查系统依赖；root 在 Debian/Ubuntu 下自动安装，非 root 跳过 apt-get
if [[ "$(id -u)" == 0 ]] && command -v apt-get >/dev/null 2>&1; then
    echo "==> 安装系统依赖"
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        ca-certificates curl git xz-utils bubblewrap
else
    for command in curl git xz; do
        if ! command -v "$command" >/dev/null 2>&1; then
            echo "缺少依赖：$command。请管理员安装 ca-certificates curl git xz-utils bubblewrap。" >&2
            exit 1
        fi
    done
fi

# 3. 使用官方安装脚本，通过 Git 安装 nvm；继承当前终端的代理设置
if [[ ! -s "$NVM_DIR/nvm.sh" || ! -x "$NVM_DIR/nvm-exec" ||
      ! -s "$NVM_DIR/bash_completion" ]] || ! bash -n "$NVM_DIR/nvm.sh"; then
    echo "==> 安装 nvm"
    curl -fSL --retry 5 --retry-all-errors --connect-timeout 20 --max-time 180 \
        "https://raw.githubusercontent.com/nvm-sh/nvm/$nvm_version/install.sh" \
        -o "$temp_dir/install-nvm.sh"
    METHOD=git PROFILE=/dev/null bash "$temp_dir/install-nvm.sh"
fi

# 4. 安装并启用 Node.js 24；显式检查退出码，兼容 nvm
echo "==> 安装并启用 Node.js 24"
. "$NVM_DIR/nvm.sh" --no-use || exit 1
nvm install -b 24 || exit 1
nvm use 24 || exit 1
nvm alias default 24 || exit 1
hash -r

# 5. 安装 Codex；二进制包下载可能较慢，请等待 npm 输出完成信息
echo "==> 安装 Codex，正在获取平台二进制包，请耐心等待"
npm install -g @openai/codex@latest --bin-links=true --loglevel=info
hash -r

# 6. 添加 nvm 和 CODEX_HOME 的 Bash 初始化配置，避免重复追加
touch "$HOME/.bashrc"

nvm_path_line="$(printf 'export NVM_DIR=%q' "$NVM_DIR")"
nvm_load_line='[ ! -s "$NVM_DIR/nvm.sh" ] || . "$NVM_DIR/nvm.sh"'
for line in "$nvm_path_line" "$nvm_load_line"; do
    grep -Fqx -- "$line" "$HOME/.bashrc" || printf '\n%s\n' "$line" >> "$HOME/.bashrc"
done

codex_home_line="$(printf 'export CODEX_HOME=%q # setup_codex' "$config_dir")"
if ! grep -Fqx -- "$codex_home_line" "$HOME/.bashrc"; then
    sed '/^export CODEX_HOME=.* # setup_codex$/d' "$HOME/.bashrc" > "$temp_dir/bashrc"
    printf '\n%s\n' "$codex_home_line" >> "$temp_dir/bashrc"
    cat -- "$temp_dir/bashrc" > "$HOME/.bashrc"
fi

# 追加启动函数，沿用 setup_cc_sub2api 的代理检查，避免重复追加。
if ! grep -Fqx '# setup_codex: Codex CLI VPN wrapper' "$HOME/.bashrc"; then
    cat >> "$HOME/.bashrc" <<'BASHRC'

# setup_codex: Codex CLI VPN wrapper
unalias codex 2>/dev/null || true
codex() {
    if curl -sI --max-time 5 www.google.com 2>/dev/null | head -1 | grep -q "200"; then
        command codex "$@"
    else
        echo -e "\033[31mVPN 未生效，不能使用 codex\033[0m" >&2
        return 1
    fi
}
BASHRC
fi

# 7. 复制配置，覆盖同名文件；权限设为仅当前用户可读写
echo "==> 复制 Codex 配置"
mkdir -p -- "$config_dir"
chmod 700 -- "$config_dir"
for file in config.toml; do
    if [[ ! "$script_dir/$file" -ef "$config_dir/$file" ]]; then
        install -m 600 -- "$script_dir/$file" "$config_dir/$file"
    fi
    chmod 600 -- "$config_dir/$file"
done

# 8. 验证安装，并添加 Deoxys 插件市场
echo "==> 验证安装"
node --version
npm --version
CODEX_HOME="$config_dir" codex --version
bwrap --version

echo "==> 添加 Deoxys 插件市场"
CODEX_HOME="$config_dir" codex plugin marketplace remove deoxys || true
CODEX_HOME="$config_dir" codex plugin marketplace add spxix/Deoxys

plugins=(
    service-foundation@deoxys
    service-delivery@deoxys
    ml-platform-ops@deoxys
    service-observability@deoxys
    integrations@deoxys
    information@deoxys
    domain-nanocc@deoxys
    domain-abra@deoxys
    obsidian@deoxys
    project-closeout@deoxys
    general@deoxys
    harness-design@deoxys
    ml-data-viewer@deoxys
    autoresearch@deoxys
)
for i in "${!plugins[@]}"; do
    printf '\n==> [%d/%d] 安装插件 %s\n' "$((i + 1))" "${#plugins[@]}" "${plugins[i]}"
    CODEX_HOME="$config_dir" codex plugin add "${plugins[i]}"
done

printf '\n安装完成。请在实际运行 Codex 的用户当前终端执行：\n'
printf '  source %q\n' "$HOME/.bashrc"
printf '然后登录 ChatGPT 订阅账号：\n  codex login\n'
printf '远程服务器可使用设备授权：\n  codex login --device-auth\n'
printf '登录状态检查：\n  codex login status\n'
printf '登录后启动：\n  codex\n'
