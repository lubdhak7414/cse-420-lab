#!/bin/bash

yacc -d -y --debug --verbose src/22299129.y
echo 'Generated the parser C file as well the header file'
g++ -Isrc -w -c -o y.o y.tab.c
echo 'Generated the parser object file'
flex src/22299129.l
echo 'Generated the scanner C file'
g++ -Isrc -fpermissive -w -c -o l.o lex.yy.c
# if the above command doesn't work try g++ -fpermissive -w -c -o l.o lex.yy.c
echo 'Generated the scanner object file'
g++ y.o l.o -o a.exe
echo 'All ready, running'
./a.exe InputOutput/input.c
echo '22299129_log'
# cat log.txt
