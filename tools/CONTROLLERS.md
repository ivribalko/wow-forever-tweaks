# Controller mapping restore

Use this tool if Share/Create or the touchpad clicks stop working on a DualSense or DualSense Edge. Close the game, then run this command from the repository root with your client’s WTF directory.

```sh
python3 tools/restore-touchpad-config.py /path/to/client/WTF
```

The tool backs up your settings and restores the controller mappings. It preserves unrelated device settings and leaves in-game action bindings unchanged.

Restart the game and try Share/Create in a menu such as profession search. The prompt may still show the left touchpad icon.
