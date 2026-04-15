#!/bin/bash
# WireGuard VPN Config Generator
# Generate WireGuard server and client configs

INTERFACE="${1:-wg0}"
SERVER_IP="${2:-10.0.0.1}"
SERVER_PORT="${3:-51820}"
CLIENTS="${4:-3}"

[ -z "$SERVER_IP" ] && {
    cat << 'EOF'
WireGuard VPN Config Generator
Usage: wireguard-setup [interface] [server_ip] [port] [clients]

Examples:
  wireguard-setup wg0 10.0.0.1 51820 5
  wireguard-setup vpn 192.168.1.1 51820 3
EOF
    exit 1
}

mkdir -p wireguard/{server,clients}

# Generate server config
cat > "wireguard/server/${INTERFACE}.conf" << SERVER
[Interface]
Address = ${SERVER_IP}/24
ListenPort = ${SERVER_PORT}
PrivateKey = $(wg genkey)
SaveConfig = true
PostUp = iptables -A FORWARD -i %i -j ACCEPT; iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -j ACCEPT; iptables -t nat -D POSTROUTING -o eth0 -j MASQUERADE

SERVER

SERVER_PUB=$(wg pubkey < "wireguard/server/${INTERFACE}.conf" 2>/dev/null || echo "SERVER_PUB_KEY")
sed -i "s/PublicKey = .*/PublicKey = ${SERVER_PUB}/" "wireguard/server/${INTERFACE}.conf"

# Generate client configs
for i in $(seq 1 $CLIENTS); do
    CLIENT_IP="10.0.0.$((i+1))"
    CLIENT_KEY=$(wg genkey)
    CLIENT_PUB=$(echo $CLIENT_KEY | wg pubkey)
    
    cat > "wireguard/clients/client${i}.conf" << CLIENT
[Interface]
PrivateKey = ${CLIENT_KEY}
Address = ${CLIENT_IP}/24
DNS = 1.1.1.1

[Peer]
PublicKey = ${SERVER_PUB}
Endpoint = ${SERVER_IP}:${SERVER_PORT}
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
CLIENT

    echo "✓ Created client${i}.conf (IP: ${CLIENT_IP})"
done

echo ""
echo "✓ Generated WireGuard configs in ./wireguard/"
echo "  Server: wireguard/server/${INTERFACE}.conf"
echo "  Clients: wireguard/clients/client{1..${CLIENTS}}.conf"
