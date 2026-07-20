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


# Fail whenever something is fishy, use -x to get verbose logfiles:
set -e -u -x

# Inputs of the bash script:
dssource="$1"	# i.e., `input_ria`
pushgitremote="$2"	# i.e., `output_ria`
SUBJECT_CSV="$3"

subject_row=$(head -n $((SLURM_ARRAY_TASK_ID + 1)) "${SUBJECT_CSV}" | tail -n 1)
subid=$(echo "$subject_row" | python -c "import sys, re; pattern = r'sub-[a-zA-Z0-9]+(?=,|$)'; matches = re.findall(pattern, sys.stdin.read()); print(matches[0] if len(matches) == 1 else 'ERROR')")

# Change to a temporary directory
cd "/scratch4/workspace/f008q9c_dartmouth_edu-stamped-phase3/jobs"
JOB_SCRATCH_DIR="$(pwd)"

# Setup: ---------------------------------------------------------------
# set up the branch:
echo '# Branch name (also used as temporary directory):'
BRANCH="job-${SLURM_ARRAY_JOB_ID}-${SLURM_ARRAY_TASK_ID}-${subid}"

cleanup() {
  set +e
  if [ -d "${JOB_SCRATCH_DIR:?}/${BRANCH:?}/ds" ]; then
    cd "${JOB_SCRATCH_DIR:?}/${BRANCH:?}/ds" 2>/dev/null || true
    datalad drop -r . --reckless availability --reckless modification >/dev/null 2>&1 || true
    git annex dead here >/dev/null 2>&1 || true
  fi
  cd "${JOB_SCRATCH_DIR:?}" 2>/dev/null || true
  rm -rf "${JOB_SCRATCH_DIR:?}/${BRANCH:?}" >/dev/null 2>&1 || true
}
trap cleanup EXIT

mkdir "${BRANCH}"
cd "${BRANCH}"

# datalad clone the input ria:
echo '# Clone the data from input RIA:'
datalad clone "${dssource}" ds -- --no-checkout
cd ds

# set up the result deposition:
echo '# Register output RIA as remote for result deposition:'
git remote add outputstore "${pushgitremote}"

# set up a new branch:
echo "# Create a new branch for this job's results:"
git checkout -b "${BRANCH}"

# always use sparse-checkout, print error when not available
if ! git sparse-checkout init --cone; then
    echo "ERROR: git sparse-checkout is not available (or failed to initialize) on this system." 1>&2
    exit 1
fi

git sparse-checkout set \
  code \
  containers \
  sourcedata/raw
git checkout -f

# Start of the application-specific code: ------------------------------

# pull down only needed session path and explicit dataset-level metadata:
echo "# Pull down the input session but don't retrieve data contents:"
datalad get -n "sourcedata/raw/${subid}"

datalad get -n "sourcedata/raw/dataset_description.json"

# Restrict each BIDS input subdataset to the current subject so BIDS apps that index the full dataset (e.g. pybids BIDSLayout) don't try to read other subjects' files, which may not be retrieved
if [ -d "sourcedata/raw/.git" ]; then
  ( cd "sourcedata/raw" && \
    ( git sparse-checkout init --no-cone 2>/dev/null && \
      { echo "${subid}"; echo 'dataset_description.json'; } | git sparse-checkout set --stdin 2>/dev/null ) ) || true
fi

# shellcheck disable=SC1091


# Link shared container image(s) so each job does not re-clone the same image.
CONTAINER_IMAGE_PATHS=(
  "containers/.datalad/environments/toy-bids-app/image"
)

for CONTAINER_JOB in "${CONTAINER_IMAGE_PATHS[@]}"; do
  CONTAINER_SHARED="/home/f008q9c_dartmouth_edu/STAMPED-dl_morphometrics_biases/studies/toy/derivatives/toy-bids-app-synthetic-attempt-003/${CONTAINER_JOB}"

  if [ ! -e "${CONTAINER_SHARED}" ] && [ ! -L "${CONTAINER_SHARED}" ]; then
    echo "ERROR: shared container image not found at ${CONTAINER_SHARED}" >&2
    exit 1
  fi

  mkdir -p "$(dirname "${CONTAINER_JOB}")"
  rm -f "${CONTAINER_JOB}"
  ln -s "${CONTAINER_SHARED}" "${CONTAINER_JOB}" || exit 1

  if [ ! -L "${CONTAINER_JOB}" ]; then
    echo "ERROR: failed to create symlink ${CONTAINER_JOB}" >&2
    exit 1
  fi
done

# datalad run:
datalad run \
	-i "code/toy-bids-app_zip.sh" \
	-i "sourcedata/raw/${subid}" \
	-i "sourcedata/raw/dataset_description.json" \
	-i "containers/.datalad/environments/toy-bids-app/image" \
	--expand inputs \
	--explicit \
	-o "${subid}_toy-bids-app-0-1-0.zip" \
	-m "toy-bids-app ${subid}" \
    "bash ./code/toy-bids-app_zip.sh ${subid} "

# Finish up:
# push result file content to output RIA storage:
echo '# Push result file content to output RIA storage:'
datalad push --to output-storage

# push the output branch:
echo '# Push the branch with provenance records:'
# DSLOCKFILE set by sbatch --export= in container.py
# shellcheck disable=SC2154
flock "${DSLOCKFILE}" git push outputstore "${BRANCH}"

echo SUCCESS