####################
# Estrela-Digital #
####################

# Install Instructions

    sudo apt-get update
    sudo apt-get install -y git
    cd /home
    git clone https://github.com/estrela-digital/estrela-digital-updates
    cd estrela-digital-updates
    chmod +x instalar.sh
    sudo ./instalar.sh

The installer asks for the license name. Without a valid
license name, the panel does not start. The installer prints
the machine fingerprint at the end — it is needed for
machine-bound licenses.

# Dashboard

    http://serverip:5000

Default login: admin / estrela123 — change the password at
the first login.

# How To

- Open the License page in the panel and enter the license
  name. The panel only works with a valid license from the
  Estrela-Digital license server.
- Add providers and channels in Config. Providers with a
  script only need the channel name — the script fetches the
  manifest URL.
- A channel with no saved manifest URL does not play.
- Recordings are off by default; switch them on in Config.

# Support

Support is provided in the Telegram support group. The group
link will be added here at launch.

# License

Estrela-Digital is licensed per server (1 month, 6 months,
1 year, lifetime). Without a valid license the panel does
not start.

© 2027 Estrela-Digital. All Rights Reserved.
