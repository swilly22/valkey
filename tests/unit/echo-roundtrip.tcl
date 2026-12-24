start_server {tags {"echo"}} {
    test {ECHO returns its argument unchanged} {
        r echo "hello world"
    } {hello world}

    test {ECHO returns an empty argument unchanged} {
        r echo ""
    } {}
}
