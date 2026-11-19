# frozen_string_literal: true

# irb loads this file, so IRB is defined, but RBS ships no signatures
# for it.
# @type const IRB: untyped

# irb keeps its history beside this file unless told otherwise, and in
# ~/.irb_history where no such file exists.
IRB.conf[:HISTORY_FILE] = '@historyFile@'
