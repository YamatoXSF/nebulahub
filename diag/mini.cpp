// Pure diagnostic file — not part of the real app.
// Tests whether create-eboot's EOF failure is tied to how MANY
// libraries/dynamic symbols the final ELF needs, by linking against
// only a minimal 2-3 libraries instead of our real app's 13.
int main() {
    return 0;
}
