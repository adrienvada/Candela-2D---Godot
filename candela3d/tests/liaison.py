"""Une mauvaise liaison entre deux jeux : liaison.py <port écouté> <port de l'hôte> <aller en ms> <gigue en ms> <pertes en %>"""
import heapq, random, select, socket, sys, time
ici, hote, aller, gigue, pertes = [int(x) for x in sys.argv[1:6]]
random.seed(1)
a = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); a.bind(("127.0.0.1", ici))
b = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); b.bind(("127.0.0.1", 0))
client = None; file = []; n = 0; fin = time.time() + 120
while time.time() < fin:
    pret, _, _ = select.select([a, b], [], [], 0.001)
    for s in pret:
        try: d, qui = s.recvfrom(65535)
        except ConnectionError: continue
        if s is a: client = qui
        if random.random() * 100 < pertes: continue
        n += 1; heapq.heappush(file, (time.time() + (aller + random.uniform(0, gigue)) / 1000, n, s is a, d))
    while file and file[0][0] <= time.time():
        _, _, vers_hote, d = heapq.heappop(file)
        if vers_hote: b.sendto(d, ("127.0.0.1", hote))
        elif client: a.sendto(d, client)
