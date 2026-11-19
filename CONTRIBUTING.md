# Contributing

Thanks for helping. Bug reports, field results (hardware, region, range, what worked and what
didn't) and pull requests are all welcome.

## Contributor licence agreement (please read)

This project is released under **GPL-2.0-or-later**. CainTech may in future offer it under
additional or different open-source terms (for example the **Apache License 2.0**). That is only
possible if CainTech has the right to relicense **every** contribution, so we ask every contributor
to agree to the following. By submitting a contribution (a pull request, patch or other material)
you agree that:

1. **Licence grant.** You grant CainTech and recipients of the software a perpetual, worldwide,
   non-exclusive, no-charge, royalty-free, irrevocable licence to use, reproduce, modify, prepare
   derivative works of, publicly display, sublicense and distribute your contribution and
   derivative works, **under GPL-2.0-or-later and under any other licence CainTech chooses**,
   including permissive licences such as Apache-2.0.
2. **Patents.** You grant the same parties a licence under any patent claims you can license that
   are necessarily infringed by your contribution, on the same terms as section 3 of the Apache
   License 2.0.
3. **Your right to grant this.** The contribution is your original work, or you otherwise have the
   right to submit it under these terms (if your employer has rights in it, they have agreed). You
   will say so in the pull request if any part comes from someone else, and under what licence.
4. **You keep your copyright.** This is a licence, not an assignment. You remain free to use your
   own contribution however you like.
5. **No warranty from you.** You provide the contribution as is.

Sign off every commit to confirm you agree (`git commit -s`), which adds:

```
Signed-off-by: Your Name <you@example.com>
```

A sign-off on this project means you accept both the
[Developer Certificate of Origin 1.1](https://developercertificate.org/) and the licence grant above.
Pull requests without a sign-off cannot be merged.

Do not submit code copied from Morse Micro's, Gateworks' or anyone else's repositories. Link to
it, or have the scripts fetch it at build time, as `build-morse.sh` does.

## Changes we can and cannot take

- **Regulatory safety first.** No default region, channel or power; no changes that raise transmit
  power, bypass the country code, or weaken WPA3-SAE / management-frame protection. Channel tables
  for new countries are welcome, **with a citation of the regulation** they come from.
- No credentials, keys, real IP plans, hostnames or site details in the code, docs or examples.
- Keep scripts POSIX-tool friendly bash with **LF line endings**.

## Before you open a pull request

```bash
bash tools/check.sh
```

This checks for CRLF line endings, runs `bash -n` on every script (and `shellcheck` if installed),
parses the Python, and greps for secrets (and runs `gitleaks` if installed). For changes to the
scripts, also test on a real Linux node with an S1G radio and say in the pull request what you
ran it on (board, OS, kernel, module, region and channel).
