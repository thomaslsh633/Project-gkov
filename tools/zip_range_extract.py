# HTTP Range 요청으로 원격 zip에서 필요한 파일만 꺼낸다 (전체 다운로드 없이).
import io, os, sys, zipfile, urllib.request

class RangeFile(io.RawIOBase):
    def __init__(self, url):
        req = urllib.request.Request(url, method="HEAD")
        with urllib.request.urlopen(req) as r:
            self.url = r.geturl()
            self.size = int(r.headers["Content-Length"])
        self.pos = 0
    def seekable(self): return True
    def readable(self): return True
    def tell(self): return self.pos
    def seek(self, off, whence=0):
        self.pos = {0: off, 1: self.pos + off, 2: self.size + off}[whence]
        return self.pos
    def readinto(self, b):
        if self.pos >= self.size: return 0
        end = min(self.size, self.pos + len(b)) - 1
        req = urllib.request.Request(self.url, headers={"Range": f"bytes={self.pos}-{end}"})
        with urllib.request.urlopen(req) as r:
            data = r.read()
        b[:len(data)] = data
        self.pos += len(data)
        return len(data)

url, dest, *names = sys.argv[1:]
z = zipfile.ZipFile(io.BufferedReader(RangeFile(url), buffer_size=1 << 20))
os.makedirs(dest, exist_ok=True)
for info in z.infolist():
    base = info.filename.split("/")[-1]
    if base in names:
        with z.open(info) as src, open(os.path.join(dest, base), "wb") as out:
            while chunk := src.read(1 << 20):
                out.write(chunk)
        print("extracted", base, info.file_size)
