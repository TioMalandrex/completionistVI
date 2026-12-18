"""Sends an .elf to the PS5 and prints what it says. usage: send.py <PS5 address> <elf>"""
import socket, sys
s = socket.create_connection((sys.argv[1], 9021), 5)
s.sendall(open(sys.argv[2], "rb").read())
s.shutdown(socket.SHUT_WR)
s.settimeout(1800) # the mod goes on talking while you play
while b := s.recv(4096):
    print(b.decode(errors="replace"), end="", flush=True)
