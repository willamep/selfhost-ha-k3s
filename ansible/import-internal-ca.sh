#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."

chain=${1:-"$HOME/ca-chain.crt"}
key=${2:-"$HOME/intermediate.key"}
dest=ansible/inventory/group_vars/all/internal_ca.yml

if [[ $(grep -c '^-----BEGIN CERTIFICATE-----' "$chain") -ne 2 ]] || grep -q 'PRIVATE KEY' "$chain"; then
  echo "Expected an intermediate certificate followed by the root certificate." >&2
  exit 1
fi
openssl verify -x509_strict -CAfile "$chain" "$chain"
cert_pub=$(openssl x509 -in "$chain" -pubkey -noout)
key_pub=$(openssl pkey -in "$key" -passin pass: -pubout)
if [[ "$cert_pub" != "$key_pub" ]]; then
  echo "The key does not match the first certificate in the chain." >&2
  exit 1
fi

export ANSIBLE_VAULT_PASSWORD_FILE="${ANSIBLE_VAULT_PASSWORD_FILE:-$PWD/ansible/vault-password.txt}"
ansible-vault view ansible/inventory/group_vars/all/vault.yml >/dev/null

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
{
  echo 'vault_internal_ca_chain: |'
  sed 's/^/  /' "$chain"
  echo
  echo 'vault_internal_ca_key: |'
  sed 's/^/  /' "$key"
} | ansible-vault encrypt --output - > "$tmp"
grep -q '^\$ANSIBLE_VAULT;' "$tmp"
mv "$tmp" "$dest"
