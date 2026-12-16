#!../lib/test-in-container-systemd.sh

set -ex

DB=$MIRRORCACHE_DB_PROVIDER
echo DB=$MIRRORCACHE_DB_PROVIDER

make install
echo MIRRORCACHE_ROOT=/srv/mirrorcache > /etc/mirrorcache/conf.env
echo MIRRORCACHE_ROOT=/srv/mirrorcache > /etc/mirrorcache/conf-subtree.env
echo MIRRORCACHE_SUBTREE=/test1       >> /etc/mirrorcache/conf-subtree.env
make setup_production_assets
make setup_system_user

mkdir -p /srv/mirrorcache
mkdir /srv/mirrorcache/test1
touch /srv/mirrorcache/test1/file1.txt

systemctl start $DB
systemctl is-active --quiet $DB || systemctl is-active $DB

make setup_system_db

wait_for_url() {
    local url="$1"
    local pattern="$2"
    local service="$3"
    local attempts="${4:-15}"

    for ((i=1; i<=attempts; i++)); do
        local out
        if out=$(curl -s "$url" 2>/dev/null) && echo "$out" | grep -q "$pattern"; then
            echo "$out" | grep "$pattern"
            return 0
        fi
        sleep 1
    done

    echo "ERROR: Timed out waiting for $url matching '$pattern' after ${attempts}s" >&2
    echo "Last curl response: $(curl -sS "$url" 2>&1 || :)" >&2
    systemctl status "$service" --no-pager || :
    journalctl -u "$service" --no-pager -n 50 || :
    return 1
}

systemctl start mirrorcache
systemctl is-active --quiet mirrorcache || systemctl is-active mirrorcache

wait_for_url "127.0.0.1:3000/download" "test1" "mirrorcache"

systemctl start mirrorcache-backstage
systemctl is-active --quiet mirrorcache || systemctl is-active mirrorcache
systemctl is-active --quiet mirrorcache-backstage || systemctl is-active mirrorcache-backstage


systemctl is-active --quiet mirrorcache-subtree || systemctl is-active mirrorcache-subtree  || journalctl -u mirrorcache-subtree || systemctl status mirrorcache-subtree

systemctl start mirrorcache-subtree

systemctl stop mirrorcache
systemctl stop mirrorcache-subtree
echo 'MOJO_LISTEN=http://*:8000' >> /etc/mirrorcache/conf.env
echo 'MOJO_LISTEN=http://*:8001' >> /etc/mirrorcache/conf-subtree.env
systemctl start mirrorcache
systemctl start mirrorcache-subtree
systemctl is-active --quiet mirrorcache || systemctl is-active mirrorcache
systemctl is-active --quiet mirrorcache-subtree || systemctl is-active mirrorcache-subtree || journalctl -u mirrorcache-subtree || systemctl status mirrorcache-subtree

wait_for_url "127.0.0.1:8000/download" "test1" "mirrorcache"
wait_for_url "127.0.0.1:8001/download" "file1.txt" "mirrorcache-subtree"
