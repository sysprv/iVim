"""Run by python when it starts.  Copied into the app by the build phase
"Python library".

Python looks for its binary modules, which are frameworks in the app, next to
sys.executable.  Inside vim that is just "python3".
"""

import os
import sys

# sys.prefix is iVim.app/python
sys.executable = os.path.join(os.path.dirname(sys.prefix), "iVim")
