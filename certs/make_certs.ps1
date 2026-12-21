# Creates the TripShare local CA (only once) and a server certificate signed by it.
# Run from the tripshare folder:  .\certs\make_certs.ps1
# OpenSSL asks for the CA passphrase. Type it yourself; it is never stored.

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

# Runs openssl and stops the script if openssl reports an error.
function Invoke-OpenSsl {
    & openssl @args
    if ($LASTEXITCODE -ne 0) { throw "openssl $($args[0]) failed" }
}

# 1. The CA: created only if it does not exist yet, so reissuing the
#    server certificate keeps the CA that the app already trusts.
if (-not (Test-Path 'ca.key')) {
    Write-Host 'Creating CA key (choose a passphrase)...'
    Invoke-OpenSsl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -aes-256-cbc -out ca.key

    Write-Host 'Creating CA certificate (3 years)...'
    Invoke-OpenSsl req -x509 -new -key ca.key -sha256 -days 1095 `
        -subj '/CN=TripShare Local CA' -config openssl.cnf -extensions ca_ext -out ca.crt
}

# 2. The server: a new key and certificate every run.
Write-Host 'Creating server key...'
Invoke-OpenSsl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out server.key

Write-Host 'Creating certificate signing request...'
Invoke-OpenSsl req -new -key server.key -subj '/CN=TripShare Server' -config openssl.cnf -out server.csr

Write-Host 'Signing server certificate with the CA (1 year)...'
Invoke-OpenSsl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -sha256 -days 365 `
    -extfile openssl.cnf -extensions server_ext -out server.crt

Remove-Item server.csr

# 3. Check that the new server certificate chains to our CA.
Invoke-OpenSsl verify -CAfile ca.crt server.crt
