# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="Python classes for working with SMB, MSRPC and Kerberos"
HOMEPAGE="https://github.com/fortra/impacket"
SRC_URI="https://files.pythonhosted.org/packages/72/44/c28ecebffd4c08d4f2caf4f7d4fd3fd9eb0124dcf15e9bf8a1e20287bcb0/impacket-${PV}-py3-none-any.whl"

S="${WORKDIR}"

LICENSE="Apache-2.0"
SLOT="0"
KEYWORDS="~amd64"
RESTRICT="mirror strip"

RDEPEND="
	dev-python/charset-normalizer
	dev-python/flask
	dev-python/ldap3
	dev-python/ldapdomaindump
	dev-python/pyasn1
	dev-python/pyasn1-modules
	dev-python/pycryptodomex
	dev-python/pyopenssl
	dev-python/six
"
BDEPEND="dev-python/pip"

src_unpack() {
	mkdir -p "${S}" || die
	cp "${DISTDIR}/${A}" "${S}/" || die
}

src_compile() {
	:
}

src_install() {
	# pip is deliberately not used here. With this wheel's version already
	# present in the live site-packages (a hand install from the redteam round)
	# pip exits 0 having installed nothing into ${D}; forced, it writes
	# .data/scripts to the REAL /usr/bin, ignoring --root, and the sandbox kills
	# it. Unpacking the wheel ourselves is exact and has no such state.
	python3 - "${S}/${A}" "${D}" <<'PYEOF'
import os, sys, sysconfig, zipfile

wheel, dest = sys.argv[1], sys.argv[2]
site = os.path.join(dest, sysconfig.get_path("purelib").lstrip("/"))

with zipfile.ZipFile(wheel) as z:
	for item in z.infolist():
		name = item.filename
		if name.endswith("/"):
			continue
		rewrite = False
		if ".data/" in name:
			_prefix, _, rest = name.partition(".data/")
			kind, _, rel = rest.partition("/")
			if kind == "scripts":
				target = os.path.join(dest, "usr/bin", rel)
				rewrite = True
			elif kind == "data":
				target = os.path.join(dest, "usr", rel)
			else:
				continue
		else:
			target = os.path.join(site, name)
		os.makedirs(os.path.dirname(target), exist_ok=True)
		data = z.read(item)
		if rewrite and data.startswith(b"#!python"):
			# Wheels carry a placeholder shebang; point it at the system python.
			data = b"#!/usr/bin/python3\n" + data.split(b"\n", 1)[1].lstrip(b"\n")
			mode = 0o755
		else:
			mode = (item.external_attr >> 16) & 0o777 or 0o644
		with open(target, "wb") as out:
			out.write(data)
		os.chmod(target, mode)
PYEOF
}
