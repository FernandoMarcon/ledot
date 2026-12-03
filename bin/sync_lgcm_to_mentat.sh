#!/bin/bash

# --- CRONJOB
# $ crontab -e
#
# add:
# 0 5,17 * * * /home/fernando/ledot/bin/sync_lgcm_to_mentat.sh
#

MENTAT="mentat"

STATE="/home/fernando/.local/state/sync-lgcm-mentat"
IGNORE="$STATE/ignore"
REPOS="$STATE/repos.tsv"
GITIGNORED="$STATE/gitignored.tsv"
LOG="$STATE/sync-lgcm-to-mentat.log"
# mkdir -p $LOGS

DIRS=( "Projects" )

echo -e "\n\n-------------------------\n" >> $LOG
echo -e "\t[ SYNC | LGCM → MENTAT ] BEGIN: $(date)" >> $LOG

get_repo_user () {
    local dirpath="$1"
    find $dirpath -type d -name ".git" -exec dirname {} \; \
        | grep -v -f $IGNORE \
        | xargs -I{} bash -c 'echo -e "{}\t$(git -C {} remote get-url origin)"' \
        | awk -F'\t' 'BEGIN {OFS = FS} {if ($2 ~ /FernandoMarcon/) print $0, "mine"; else print $0, "other"}' \
        > $REPOS
    }

# --- ~/Projects
DIR="${DIRS[0]}"
IN="$HOME/$DIR/"
OUT="/home/fm/$DIR/"
echo -e "\t[ SYNC | LGCM → MENTAT ] $IN → $OUT" >> $LOG

# find all .git/ dirs
echo -e "\t[ SYNC | LGCM → MENTAT ] GIT DIRS:" >> $LOG
get_repo_user "$IN"

# add, commit & push all my repos
echo -e "\t[ SYNC | LGCM → MENTAT ] ADD, COMMIT & PUSH my repos:" >> $LOG
for repo in $(grep 'mine' $REPOS | cut -f1 ); do

    REPOSTATUS=$(git -C $repo status -s | wc -l | cut -f1)
    if [ $REPOSTATUS -gt 0 ]; then
        echo -e "\t$repo: updating"

        echo -e "\tgit -C $repo/ add --all"
        git -C "$repo/" add --all

        echo  -e "\tgit -C $repo/ commit -m 'auto-sync (LGCM → MENTAT)'"
        git -C "$repo/" commit -m 'auto-sync (LGCM → MENTAT)'

        echo -e "\t git -C $repo/ pull"
        git -C "$repo/" pull

        echo -e "\t git -C $repo/ push"
        git -C "$repo/" push
    else
        echo -e "\t$repo/: already updated"
    fi
done

# grep 'mine' $REPOS | cut -f1 | xargs -I{} git -C "{}" ls-files --others --exclude-standard > $GITIGNORED 
grep 'mine' $REPOS | cut -f1 | xargs -I{} bash -c 'echo -e \"{}\t$(git -C {} status -s --ignored | cut -f2 -d$\' \')"' >> $GITIGNORED
cat $GITIGNORED

# rsync -av --no-owner --no-group --info=progress2 "$IN" "$MENTAT:$OUT" >> $LOG


# --- END
echo -e "\t[ SYNC | LGCM → MENTAT ] END: $(date)" >> $LOG
