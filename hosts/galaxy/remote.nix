# galaxy as a Rex remote of the Mac, which both hosts' files read: the
# loopback port on galaxy where each of the Mac's forwards lands, and
# the port on the Mac of the secrets broker that answers galaxy alone.
{
  brokerPort = 7303;
  ports = {
    appearance = 7300;
    op-broker = 7302;
    secretive = 7298;
  };
}
