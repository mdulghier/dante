# MLS test vectors

These files are the cipher suite 2 cases (`MLS_128_DHKEMP256_AES128GCM_SHA256_P256`, the one DAVE
uses) of the interoperability test vectors published by the MLS working group:

https://github.com/mlswg/mls-implementations/tree/main/test-vectors
(commit `89134d5de0222bd99598ba5849003d2e85e63116`)

They were made by other MLS implementations. `../mls_tests.blood` checks this package against them,
which is what shows that it agrees with those implementations and not only with itself.

What was taken:

- `crypto-basics`, `key-schedule`, `transcript-hashes`, `welcome`: the one suite 2 case of each.
- `tree-validation`: the suite 2 cases under 10 kB.
- `treekem`: the first seven suite 2 cases.
- `passive-client-welcome`: all eight suite 2 cases.
- `passive-client-handling-commit`: cases 13, 14, 19, 20 and 21, the suite 2 ones whose commits
  only add, update or remove members.
- `tree-operations`: all five cases. They are for suite 1, whose trees hash the same way.

The upstream repository has no licence file. Its format is described in `test-vectors.md` there.
