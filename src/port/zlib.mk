# zlib (third_party/zlib), for the screen captures' PNG files and the
# updater's zip: the parts that work on memory, without gzip files.
ZLIB_SRCS = adler32.c compress.c crc32.c deflate.c inffast.c inflate.c \
            inftrees.c trees.c uncompr.c zutil.c
# Its own warnings are left alone (-w): the sources are kept as they are.
ZLIB_CFLAGS = -std=gnu11 -w -DHAVE_UNISTD_H=1
