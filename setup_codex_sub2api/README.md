# Codex 安装与 Sub2API 配置

> [!NOTE]
> 本目录适用于**只使用 Sub2API** 的场景：安装 Codex CLI 与 Deoxys 插件时，会直接将本地准备好的 **Sub2API 凭据（`auth.json`）与服务配置（`config.toml`）** 预先写入目标配置目录。
> 如果有自己的 ChatGPT 官方账号、希望安装后自行登录而不预置凭据，请使用 [`../setup_codex/`](../setup_codex/README.md)。

## 文件说明

- `setup.sh`：统一安装脚本；以 root 在 Debian / Ubuntu 下执行时自动安装系统依赖，非 root 执行时跳过 `apt-get` 并检查依赖是否已就绪。
- `config.toml`：安装时使用的配置模板，可修改模型、服务地址、权限和终端设置。
- `auth.example.json`：仅含占位密钥的认证示例，可复制为 `auth.json` 后填写。
- `auth.json`：自行创建的认证文件，已通过 `.gitignore` 忽略，不应提交。

## 安装前准备

脚本需要 Bash 和网络，会继承当前终端的代理环境变量。请使用实际运行 Codex 的用户执行 `setup.sh`（root 在 Debian / Ubuntu 下会自动安装系统依赖，普通用户需确保依赖已安装）。

1. 进入本项目目录。
2. 从示例创建 `auth.json`，再将 `YOUR_API_KEY` 替换为所用模型服务的 API Key。已有认证文件时不要覆盖：

   ```bash
   cp -n auth.example.json auth.json
   chmod 600 auth.json
   ```

3. 检查 `config.toml` 中的 `model`、`review_model` 和 `[model_providers.OpenAI]` 下的 `base_url`。当前模板指向第三方服务；请按实际服务修改地址和模型，并使用对应的 Key。

当前模板默认开启 **Full Access**，禁用沙箱和命令审批：

```toml
sandbox_mode = "danger-full-access"
approval_policy = "never"
```

这两项位于文件顶层，应写在第一个 `[配置段]` 之前。

## 安装与启动

在项目目录执行安装脚本：

```bash
bash setup.sh
source ~/.bashrc
codex
```

脚本会配置 Bash 的 nvm 初始化，并将配置文件覆盖复制到 `${CODEX_HOME:-$HOME/.codex}`；请用运行 Codex 的用户执行。

安装操作开始前，脚本会提示开启代理。请确认当前终端的代理可用后按回车继续；否则按 Ctrl+C 退出。此步骤为人工确认，不会自动检测代理连通性；没有交互终端时会取消安装。

如需指定配置目录，在安装和后续启动时使用同一个 `CODEX_HOME`：

```bash
export CODEX_HOME=/path/to/codex-config
bash setup.sh
source ~/.bashrc
codex
```

新终端也需要设置这个环境变量。脚本不会自动保存自定义 `CODEX_HOME`。

## 修改配置与检查

本目录的 `config.toml` 是安装模板；修改它不会自动更新已经安装的配置。重新运行安装脚本会再次安装/更新 CLI 和插件，并覆盖目标配置。

仅检查脚本语法，无需实际安装：

```bash
bash -n setup.sh
```

使用 Python 3.11 或更高版本检查 TOML：

```bash
python3 -c 'import tomllib; tomllib.load(open("config.toml", "rb"))'
```

不要在日志、提交或问题描述中包含 API Key。`.gitignore` 不会取消对已被 Git 跟踪文件的跟踪；若曾提交 `auth.json`，需另行移除跟踪，并更换已泄露的 Key。
