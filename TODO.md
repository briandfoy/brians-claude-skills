# To do

* Create the Bitbucket backup of this repo. Bitbucket no longer accepts
  app passwords, so this needs either an OAuth consumer with the
  `repository:admin` permission or a new API token that can administer
  repositories. Then use the `create-mirrored-repos` skill, which adds
  Bitbucket to the `all` remote.
