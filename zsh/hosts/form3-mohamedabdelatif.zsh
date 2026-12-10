# Form3 work laptop (macOS). Loaded after conf.d/, before ~/.zshrc.local.

export CLOUDSDK_PYTHON="/opt/homebrew/bin/python3"
export GOPATH="$HOME/go"
export GOBIN="$GOPATH/bin"
export GOPRIVATE="github.com/form3tech/*"

# 1Password SSH agent
export SSH_AUTH_SOCK=~/Library/Group\ Containers/2BUA8C4S2C.com.1password/t/agent.sock

# Corporate CA bundle for tools that don't read the system keychain
export AWS_CA_BUNDLE=/Users/Shared/form3-certs/ca-certificates.crt
export NODE_EXTRA_CA_CERTS=/Users/Shared/form3-certs/ca-certificates.crt
export SSL_CERT_FILE=/Users/Shared/form3-certs/ca-certificates.crt
export REQUESTS_CA_BUNDLE=/Users/Shared/form3-certs/ca-certificates.crt
export HTTPLIB2_CA_CERTS=/Users/Shared/form3-certs/ca-certificates.crt
export GRPC_DEFAULT_SSL_ROOTS_FILE_PATH=/Users/Shared/form3-certs/ca-certificates.crt

typeset -U path PATH
[[ -d $GOBIN ]] && path+=("$GOBIN")
path+=("${KREW_ROOT:-$HOME/.krew}/bin")
path+=("/opt/homebrew/share/google-cloud-sdk/bin")
