#!/bin/sh
set -e

echo "=== Vault Init: Waiting for Vault to be ready ==="
until vault status > /dev/null 2>&1; do
  sleep 1
done

echo "=== Vault Init: Writing secrets for ex1, ex2, ex3 ==="
vault kv put secret/ex1 \
  db.username=pilot \
  db.password=pilot1234 \
  redis.password=""

vault kv put secret/ex2 \
  db.username=pilot \
  db.password=pilot1234 \
  redis.password=""

vault kv put secret/ex3 \
  db.username=pilot \
  db.password=pilot1234 \
  redis.password=""

echo "=== Vault Init: Secrets written successfully ==="
vault kv get secret/ex1
vault kv get secret/ex2
vault kv get secret/ex3
