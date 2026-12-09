# galaxy as a remote of the Mac, which both hosts' files read: the
# public address its initrd takes the unlock on, the loopback port on
# galaxy where each of the Mac's forwards lands, and the port on the
# Mac of the secrets broker that answers galaxy alone.
{
  # The tailnet is not up in the initrd.
  address = "65.108.137.242";
  brokerPort = 7303;
  ports = {
    appearance = 7300;
    op-broker = 7302;
    secretive = 7298;
  };
}
