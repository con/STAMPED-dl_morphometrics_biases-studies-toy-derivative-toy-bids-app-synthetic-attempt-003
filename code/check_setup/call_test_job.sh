#!/bin/bash
#SBATCH --partition=cpu
#SBATCH --cpus-per-task=1
#SBATCH --mem=2048M
#SBATCH --time=00:15:00

# shellcheck disable=SC1091
export PATH=/home/f008q9c_dartmouth_edu/STAMPED-dl_morphometrics_biases/envs/.pixi/envs/babs/bin:/usr/bin:/bin
export HOME="${SLURM_TMPDIR:-/tmp}/stamped-home-${SLURM_JOB_ID:-manual}-${SLURM_ARRAY_TASK_ID:-0}"
export XDG_CACHE_HOME="${SLURM_TMPDIR:-/tmp}/stamped-cache-${SLURM_JOB_ID:-manual}-${SLURM_ARRAY_TASK_ID:-0}"
mkdir -p "$HOME" "$XDG_CACHE_HOME"


# Where the analysis folder is:
path_check_setup="/home/f008q9c_dartmouth_edu/STAMPED-dl_morphometrics_biases/studies/toy/derivatives/toy-bids-app-synthetic-attempt-003/code/check_setup"

# Fail whenever something is fishy, use -x to get verbose logfiles:
set -e -u -x

# NOTE: There is no input argument for this bash file.

# Change to a temporary directory
cd "/scratch4/workspace/f008q9c_dartmouth_edu-stamped-phase3/jobs"

# Call `test_job.py`:
# get which python:
echo '# Call `test_job.py`:'
which_python=$(which python)
current_pwd=${PWD}
# call `test_job.py`:
echo 'Calling `test_job.py`...'
"${which_python}" "/home/f008q9c_dartmouth_edu/STAMPED-dl_morphometrics_biases/studies/toy/derivatives/toy-bids-app-synthetic-attempt-003/code/check_setup/test_job.py" --path-workspace "${PWD}" --path-check-setup "/home/f008q9c_dartmouth_edu/STAMPED-dl_morphometrics_biases/studies/toy/derivatives/toy-bids-app-synthetic-attempt-003/code/check_setup"

echo SUCCESS