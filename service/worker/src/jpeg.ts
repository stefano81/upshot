/// JPEG marker-segment sanitization (decided 2026-12-18, the last
/// pre-deployment security-gate item; docs/WORKER_DESIGN.md
/// "Endpoints"). A byte-level walk — never a decode — that drops
/// the metadata segments an image can carry and copies everything
/// else verbatim:
///
/// - APP1 (FFE1): EXIF and XMP — the GPS carriers. Dropped.
/// - COM (FFFE): comments — a classic free-text leak. Dropped.
/// - APP0 (JFIF) and APP2 (ICC) are KEPT (function, not
///   metadata), which makes the strip a byte-exact no-op for
///   artifacts the app re-encodes: the record's photo.artifactHash
///   then still equals the stored bytes' hash. Only nonstandard
///   clients diverge; their objects carry a `stripped`
///   custom-metadata flag, and the received-bytes hash stays in
///   `sha256`.
/// - Anything unparseable as JPEG structure is rejected by the
///   caller (422): out of contract, and a loud canary if the app's
///   encoder ever regresses.
///
/// Not a steganography defense — entropy data passes through
/// untouched by design; this removes inadvertent metadata, not
/// hidden channels.

export type JpegStrip = { ok: true; bytes: Uint8Array; stripped: boolean } | { ok: false };

/** APP1 and COM are the dropped segments; everything else passes. */
const APP1 = 0xe1;
const COM = 0xfe;
const SOI = 0xd8;
const EOI = 0xd9;
const SOS = 0xda;

/** Structural walk: single pass, zero-copy when nothing is dropped. */
export function stripJpegMetadata(input: Uint8Array): JpegStrip {
  if (input.length < 4 || input[0] !== 0xff || input[1] !== SOI) return { ok: false };

  const chunks: Uint8Array[] = [input.subarray(0, 2)];
  let stripped = false;
  let i = 2;

  while (true) {
    if (i >= input.length || input[i] !== 0xff) return { ok: false };
    const runStart = i;
    while (i < input.length && input[i] === 0xff) i++;
    if (i >= input.length) return { ok: false };
    const marker = input[i];
    i++;

    if (marker === EOI) {
      // EOI must end the file — trailing garbage is out of contract.
      if (i !== input.length) return { ok: false };
      chunks.push(input.subarray(runStart, i));
      break;
    }
    if (marker === 0x00 || marker === 0x01 || (marker >= 0xd0 && marker <= 0xd7)) {
      // Standalone markers are only valid inside entropy data.
      return { ok: false };
    }

    if (marker === SOS) {
      // Start of scan: a length-bearing header, then entropy-coded
      // data in which FF00 is a stuffed byte and RSTn are restart
      // markers — both copied verbatim — until the next real
      // marker (progressive files have several scans).
      const header = segmentEnd(input, i);
      if (header === null) return { ok: false };
      const entropyStart = header;
      chunks.push(input.subarray(runStart, entropyStart));
      i = entropyStart;
      while (i < input.length) {
        if (input[i] !== 0xff) {
          i++;
          continue;
        }
        if (i + 1 >= input.length) return { ok: false };
        const next = input[i + 1];
        if (next === 0x00 || (next >= 0xd0 && next <= 0xd7)) {
          i += 2;
          continue;
        }
        break;
      }
      chunks.push(input.subarray(entropyStart, i));
      continue;
    }

    const end = segmentEnd(input, i);
    if (end === null) return { ok: false };
    if (marker === APP1 || marker === COM) {
      stripped = true;
    } else {
      chunks.push(input.subarray(runStart, end));
    }
    i = end;
  }

  if (!stripped) return { ok: true, bytes: input, stripped: false };
  let total = 0;
  for (const c of chunks) total += c.length;
  const out = new Uint8Array(total);
  let at = 0;
  for (const c of chunks) {
    out.set(c, at);
    at += c.length;
  }
  return { ok: true, bytes: out, stripped: true };
}

/**
 * Reads the 2-byte big-endian length at `i` (the length counts
 * itself, so ≥ 2) and returns the segment's end offset, or null
 * when the header is truncated or the segment overruns the input.
 */
function segmentEnd(input: Uint8Array, i: number): number | null {
  if (i + 2 > input.length) return null;
  const length = (input[i] << 8) | input[i + 1];
  if (length < 2 || i + length > input.length) return null;
  return i + length;
}
