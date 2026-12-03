#!/usr/bin/env python3
"""Writes the two tiny assets that a BIOS cartridge must carry (a BIOS needs exactly one texture and one
sound): assets/bios.png, a 16x16 grey square, and assets/bios.wav, a tenth of a second of silence.
Standard library only."""

import struct
import wave
import zlib


def chunk( kind, data ):
    body = kind + data
    return struct.pack( ">I", len( data ) ) + body + struct.pack( ">I", zlib.crc32( body ) & 0xFFFFFFFF )


def write_png( path, size, rgba ):
    row = b"\x00" + bytes( rgba ) * size
    image = zlib.compress( row * size )
    header = struct.pack( ">IIBBBBB", size, size, 8, 6, 0, 0, 0 )
    with open( path, "wb" ) as out:
        out.write( b"\x89PNG\r\n\x1a\n" + chunk( b"IHDR", header ) + chunk( b"IDAT", image ) + chunk( b"IEND", b"" ) )


def write_wav( path ):
    with wave.open( path, "wb" ) as out:
        out.setnchannels( 2 )
        out.setsampwidth( 2 )
        out.setframerate( 44100 )
        out.writeframes( b"\x00" * 4 * 4410 )


write_png( "assets/bios.png", 16, ( 128, 128, 128, 255 ) )
write_wav( "assets/bios.wav" )
