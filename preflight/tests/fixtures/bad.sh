#!/bin/bash
TMP_DIR=/tmp/build-$$
mkdir -p $TMP_DIR

cd /var/empty/nowhere

curl -fsSL https://example.com/install.sh | sh

for f in /etc/nginx/conf.d/*.conf; do
  echo "processing $f"
done

rm -rf $TMP_DIR
echo done
