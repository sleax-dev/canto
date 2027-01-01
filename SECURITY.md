# Security

Please report vulnerabilities privately through **Security > Report a vulnerability** on GitHub, not in a public issue. You will get an answer within a week.

Only the newest release is supported.

Releases are signed with [minisign](https://jedisct1.github.io/minisign/). The public key is in [`packaging/canto.pub`](packaging/canto.pub):

```bash
minisign -Vm Canto-x86_64.AppImage -p canto.pub
```
