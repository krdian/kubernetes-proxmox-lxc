#!/bin/bash

sudo containerd config default | sudo tee /etc/containerd/config.toml
sudo sed -i "s/ SystemdCgroup = false/ SystemdCgroup = true/" /etc/containerd/config.toml
sudo systemctl restart containerd
