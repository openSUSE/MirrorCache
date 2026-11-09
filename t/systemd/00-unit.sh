#!../lib/test-in-container-systemd.sh

set -ex

# Ensure test packages are installed if reusing a previously cached container image
for pkg in perl-Mojolicious-Plugin-OAuth2 perl-Test-MockModule perl-Test-Most; do
    rpm -q "$pkg" || zypper -n in "$pkg"
done

make test_unit
