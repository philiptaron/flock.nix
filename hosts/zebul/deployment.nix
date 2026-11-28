{
  # Colmena runs here, so zebul is deployed in place, with `colmena apply-local --sudo`, and never
  # over SSH.
  deployment.allowLocalDeployment = true;
  deployment.targetHost = null;
}
