# meta-security-lab

Custom Yocto layer that carries every project change as recipes and
`.bbappend` files, so upstream layers stay pristine.

Layout:
- `recipes-example/smoke/`  — tiny reference program (used to sanity-check builds).
- (later phases add `recipes-security/`, TF-A/OP-TEE `.bbappend`s, kernel
  config fragments, image recipes, etc.)
