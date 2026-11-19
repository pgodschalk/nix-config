# Hands interactive terminal sessions over to Nushell while zsh stays
# the login shell: a command run over ssh (`zsh -c ...`) or a tool
# reading the environment (`zsh -i -c env`) keeps zsh. Inside Nushell
# NU_VERSION is set, so a `zsh` started from there stays zsh, and
# ZSH_NO_NUSHELL=1 opts out by hand.

if [[ -o interactive && -z $ZSH_EXECUTION_STRING && -t 0 && -t 1 ]] \
  && [[ -z ${NU_VERSION-} && -z ${ZSH_NO_NUSHELL-} ]] \
  && (($+commands[nu])); then
  exec nu
fi
