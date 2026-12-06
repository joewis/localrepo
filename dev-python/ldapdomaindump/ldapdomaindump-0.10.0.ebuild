# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="Convert LDAP domain dumps into grep-able/comparable HTML and JSON"
HOMEPAGE="https://github.com/dirkjanm/ldapdomaindump"
SRC_URI="https://files.pythonhosted.org/packages/8a/91/5a0015375d5bcc3667f92692e9a244803b9a0e4b651b29a5682e1647669a/ldapdomaindump-${PV}-py3-none-any.whl"

S="${WORKDIR}"

LICENSE="GPL-3"
SLOT="0"
KEYWORDS="~amd64"
RESTRICT="mirror strip"

RDEPEND="
	dev-python/dnspython
	dev-python/ldap3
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
