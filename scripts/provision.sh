#!/bin/bash

install=(  apt-transport-https 	ca-certificates 	curl 	gnupg2 	software-properties-common 	lsof 	sudo 	bash-completion 	wget )
swapoff -a
apt-get update && apt install ${install[@]} --no-install-recommends -y
curl -fsSL https://download.docker.com/linux/debian/gpg > /etc/apt/trusted.gpg.d/docker.asc
add-apt-repository  -y  "deb [arch=amd64] https://download.docker.com/linux/debian \
  $(lsb_release -cs) \
  stable"
apt-get update && apt-get install docker-ce docker-ce-cli containerd.io -y
cat > /etc/docker/daemon.json <<EOF
{
  "exec-opts": ["native.cgroupdriver=systemd"],
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "100m"
  },
  "storage-driver": "overlay2",
  "iptables": false,
  "ip-masq": false
}
EOF
mkdir -p /etc/systemd/system/docker.service.d
systemctl daemon-reload
systemctl restart docker

curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.31/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
sudo echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.33/deb/ /" > /etc/apt/sources.list.d/kubernetes.list
apt update
apt-get install -y kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl
cat > /etc/init.d/kmsg << EOF
#!/bin/sh
### BEGIN INIT INFO
# Provides:          prerequisite kubernetes
# Required-Start:    $all
# Required-Stop:
# Default-Start:     2 3 4 5
# Default-Stop:
# Short-Description: prerequisite kubernetes
### END INIT INFO
case "\${1}" in
  start)
      ln -s /dev/console /dev/kmsg
      mount --make-rshared /
      ;;
  stop)
      rm /dev/kmsg
      ;;
  *)
      echo "Usage: \${0} {start|stop}"
      exit 1
      ;;
esac
EOF
chmod +x /etc/init.d/kmsg
cat > /etc/systemd/system/kmsg.service << EOF
[Unit]
Description=prerequisite kubernetes
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/etc/init.d/kmsg start
ExecStop=/etc/init.d/kmsg stop
[Install]
WantedBy=default.target
EOF
systemctl enable kmsg.service
systemctl start kmsg.service
wget https://github.com/derailed/k9s/releases/download/v0.50.4/k9s_linux_amd64.deb && apt install ./k9s_linux_amd64.deb && rm k9s_linux_amd64.deb
sudo containerd config default | sudo tee /etc/containerd/config.toml
sudo sed -i "s/            SystemdCgroup = false/            SystemdCgroup = true/" /etc/containerd/config.toml
sudo systemctl restart containerd
cat <<EOF | sudo tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sudo sysctl --system

