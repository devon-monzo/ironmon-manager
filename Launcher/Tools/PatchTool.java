import java.io.*;
import java.nio.file.*;
import java.security.MessageDigest;
import java.util.zip.CRC32;

// Applies IPS / UPS / BPS ROM patches.
//   java -cp Tools PatchTool apply <patch> <in.gba> <out.gba>
//   java -cp Tools PatchTool sha1 <file>
public class PatchTool {
    public static void main(String[] a) throws Exception {
        if (a[0].equals("sha1")) { System.out.println(sha1(Files.readAllBytes(Paths.get(a[1])))); return; }
        byte[] p = Files.readAllBytes(Paths.get(a[1])), src = Files.readAllBytes(Paths.get(a[2]));
        String magic = new String(p, 0, 4, "ISO-8859-1");
        byte[] out = magic.equals("UPS1") ? ups(p, src) : magic.equals("BPS1") ? bps(p, src)
                   : magic.startsWith("PATC") ? ips(p, src) : null;
        if (out == null) throw new IOException("Unknown patch format");
        Files.write(Paths.get(a[3]), out);
        System.out.println("patched sha1=" + sha1(out));
    }
    static String sha1(byte[] b) throws Exception {
        StringBuilder s = new StringBuilder();
        for (byte x : MessageDigest.getInstance("SHA-1").digest(b)) s.append(String.format("%02x", x));
        return s.toString();
    }
    static long crc(byte[] b, int off, int len) { CRC32 c = new CRC32(); c.update(b, off, len); return c.getValue(); }
    static long u32(byte[] b, int i) { return (b[i] & 0xffL) | (b[i+1] & 0xffL) << 8 | (b[i+2] & 0xffL) << 16 | (b[i+3] & 0xffL) << 24; }
    static int pos;
    static long vlq(byte[] b) {   // UPS/BPS variable-length number
        long data = 0, shift = 1;
        while (true) { int x = b[pos++] & 0xff; data += (x & 0x7f) * shift; if ((x & 0x80) != 0) break; shift <<= 7; data += shift; }
        return data;
    }
    static void check(boolean ok, String what) throws IOException { if (!ok) throw new IOException(what); }
    static byte[] ups(byte[] p, byte[] src) throws IOException {
        int end = p.length - 12; pos = 4;
        long inSize = vlq(p), outSize = vlq(p);
        check(src.length == inSize && crc(src, 0, src.length) == u32(p, end), "This ROM is not the one the patch was made for");
        byte[] out = new byte[(int) outSize];
        System.arraycopy(src, 0, out, 0, (int) Math.min(src.length, outSize));
        int o = 0;
        while (pos < end) {
            o += vlq(p);
            while (true) { int x = p[pos++] & 0xff; if (x == 0) { o++; break; } if (o < out.length) out[o] ^= (byte) x; o++; }
        }
        check(crc(out, 0, out.length) == u32(p, end + 4), "Patched ROM checksum mismatch");
        return out;
    }
    static byte[] bps(byte[] p, byte[] src) throws IOException {
        int end = p.length - 12; pos = 4;
        long srcSize = vlq(p), tgtSize = vlq(p), meta = vlq(p); pos += meta;
        check(src.length == srcSize && crc(src, 0, src.length) == u32(p, end), "This ROM is not the one the patch was made for");
        byte[] out = new byte[(int) tgtSize]; int o = 0, srcRel = 0, tgtRel = 0;
        while (pos < end) {
            long d = vlq(p); int len = (int) (d >> 2) + 1, mode = (int) (d & 3);
            if (mode == 0) { System.arraycopy(src, o, out, o, len); o += len; }
            else if (mode == 1) { System.arraycopy(p, pos, out, o, len); pos += len; o += len; }
            else { long v = vlq(p); int off = (int) (v >> 1) * ((v & 1) != 0 ? -1 : 1);
                if (mode == 2) { srcRel += off; while (len-- > 0) out[o++] = src[srcRel++]; }
                else { tgtRel += off; while (len-- > 0) out[o++] = out[tgtRel++]; } }
        }
        check(crc(out, 0, out.length) == u32(p, end + 4), "Patched ROM checksum mismatch");
        return out;
    }
    static byte[] ips(byte[] p, byte[] src) throws IOException {
        byte[] out = src.clone(); int i = 5;
        while (i + 3 <= p.length && !new String(p, i, 3, "ISO-8859-1").equals("EOF")) {
            int off = (p[i] & 0xff) << 16 | (p[i+1] & 0xff) << 8 | (p[i+2] & 0xff); int len = (p[i+3] & 0xff) << 8 | (p[i+4] & 0xff); i += 5;
            if (len == 0) { int rl = (p[i] & 0xff) << 8 | (p[i+1] & 0xff); byte v = p[i+2]; i += 3;
                if (off + rl > out.length) out = java.util.Arrays.copyOf(out, off + rl); java.util.Arrays.fill(out, off, off + rl, v); }
            else { if (off + len > out.length) out = java.util.Arrays.copyOf(out, off + len); System.arraycopy(p, i, out, off, len); i += len; }
        }
        return out;
    }
}
