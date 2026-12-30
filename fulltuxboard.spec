%global upstream_name FullTuxBoard

Name:           fulltuxboard
Version:        1.0.1
Release:        1%{?dist}
Summary:        Full-size ANSI and numpad touch virtual keyboard for KDE Plasma 6
License:        MIT
URL:            https://github.com/jpeterson42410/%{upstream_name}
Source0:        %{url}/archive/v%{version}/%{upstream_name}-%{version}.tar.gz

BuildArch:      noarch
BuildRequires:  python3
BuildRequires:  systemd-rpm-macros
Requires:       plasma-workspace
Requires:       python3

%description
FullTuxBoard is a full-size ANSI plus numpad touchscreen virtual keyboard for
KDE Plasma 6 on Wayland. It features a Super-Tux cape key, icon-first media
and Fn row, one-tap Copy and Paste, Numpad-to-Arrow toggle, a zero-dependency
/dev/uinput key injector, and optional native KWin Wayland auto-popup helpers.

%prep
%autosetup -n %{upstream_name}-%{version}

%build
# Pure QML/Python package; no compilation required.

%install
# KDE Plasma 6 widget
install -d %{buildroot}%{_datadir}/plasma/plasmoids/org.fullboard.plasmoid
cp -a plasmoid/. %{buildroot}%{_datadir}/plasma/plasmoids/org.fullboard.plasmoid/
find %{buildroot}%{_datadir}/plasma/plasmoids/org.fullboard.plasmoid \
    \( -name '__pycache__' -o -name '*.pyc' \) -exec rm -rf {} +

for script in %{buildroot}%{_datadir}/plasma/plasmoids/org.fullboard.plasmoid/contents/scripts/*.py; do
    chmod 0755 "$script"
    sed -i '1s|^#!/usr/bin/env python3$|#!/usr/bin/python3|' "$script"
done

# udev rule granting active desktop user access to /dev/uinput
install -Dm0644 deploy/99-fullboard-uinput.rules \
    %{buildroot}%{_udevrulesdir}/99-fullboard-uinput.rules

# Helper CLI commands to enable/disable KWin Wayland auto-popup
install -Dm0755 deploy/enable-autopopup.sh %{buildroot}%{_bindir}/fulltuxboard-enable-autopopup
sed -i '1s|^#!/usr/bin/env bash$|#!/usr/bin/bash|' %{buildroot}%{_bindir}/fulltuxboard-enable-autopopup

install -Dm0755 deploy/disable-autopopup.sh %{buildroot}%{_bindir}/fulltuxboard-disable-autopopup
sed -i '1s|^#!/usr/bin/env bash$|#!/usr/bin/bash|' %{buildroot}%{_bindir}/fulltuxboard-disable-autopopup

%check
python3 -m json.tool %{buildroot}%{_datadir}/plasma/plasmoids/org.fullboard.plasmoid/metadata.json >/dev/null
python3 -m py_compile %{buildroot}%{_datadir}/plasma/plasmoids/org.fullboard.plasmoid/contents/scripts/*.py
rm -rf %{buildroot}%{_datadir}/plasma/plasmoids/org.fullboard.plasmoid/contents/scripts/__pycache__
bash -n %{buildroot}%{_bindir}/fulltuxboard-enable-autopopup %{buildroot}%{_bindir}/fulltuxboard-disable-autopopup

%files
%license LICENSE
%doc README.md
%{_bindir}/fulltuxboard-enable-autopopup
%{_bindir}/fulltuxboard-disable-autopopup
%{_udevrulesdir}/99-fullboard-uinput.rules
%{_datadir}/plasma/plasmoids/org.fullboard.plasmoid/

%changelog
* Wed Dec 30 2026 Jpeterson42410 <Jpeterson42410@users.noreply.github.com> - 1.0.1-1
- Initial Fedora COPR RPM package for FullTuxBoard
