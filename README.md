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

# Port

The panel address ends with a port number. By default the
panel uses port 5000, so the address is:

    http://serverip:5000

If port 5000 is already used by another program on your
server, or if you simply prefer another port, you can change
it. Nothing else changes: the license, the channels and the
settings stay the same — only the number at the end of the
address changes.

## Choosing the port during installation

Run the installer with the port you want, for example 8080:

    sudo PORTA=8080 ./instalar.sh

After the installation, open the panel at:

    http://serverip:8080

## Changing the port on a panel that is already installed

1. Open the service settings:

       sudo systemctl edit painel-estrela

2. Add these two lines (change 8080 to the port you want):

       [Service]
       Environment=PORTA=8080

   Save and close the file.

3. Reload the service configuration and restart the panel:

       sudo systemctl daemon-reload
       sudo systemctl restart painel-estrela

4. Open the panel at the new address:

       http://serverip:8080

The new port must be free (not used by another program) and
open in the firewall. If the panel does not open after the
change, check that the port is free and that the firewall
allows it.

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
