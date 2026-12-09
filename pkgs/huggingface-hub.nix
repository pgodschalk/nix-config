# huggingface-hub, which provides the `hf` command, on this scope's
# hf-xet, which offers X25519MLKEM768 first.
{
  hf-xet,
  python3Packages,
}:
python3Packages.huggingface-hub.override { inherit hf-xet; }
