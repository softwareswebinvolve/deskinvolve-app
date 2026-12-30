# a current Ruby (Homebrew's own copy, used read-only) with gems kept in the tools folder
# Source env.sh first. Set RUBY_BIN to use another Ruby.
export GEM_HOME=$DESKINVOLVE_TOOLS/gems GEM_PATH=$DESKINVOLVE_TOOLS/gems
export PATH=$GEM_HOME/bin:${RUBY_BIN:-/opt/homebrew/Library/Homebrew/vendor/portable-ruby/current/bin}:$PATH
export LANG=en_US.UTF-8 CP_HOME_DIR=$DESKINVOLVE_TOOLS/cocoapods COCOAPODS_DISABLE_STATS=true
