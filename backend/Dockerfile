FROM mcr.microsoft.com/dotnet/sdk:8.0 AS build
WORKDIR /src
COPY ["MMSERP.Api.csproj", "./"]
RUN dotnet restore
COPY . .
RUN dotnet publish -c Release -o /app/out

FROM mcr.microsoft.com/dotnet/aspnet:8.0 AS runtime
WORKDIR /app

# Allow TLS 1.0 handshake for legacy SQL Server 2012 (11.0.2100) during testing
RUN printf '%s\n' \
    'openssl_conf = openssl_init' \
    '' \
    '[openssl_init]' \
    'providers = provider_sect' \
    'ssl_conf = ssl_sect' \
    '' \
    '[provider_sect]' \
    'default = default_sect' \
    '' \
    '[default_sect]' \
    'activate = 1' \
    '' \
    '[ssl_sect]' \
    'system_default = system_default_sect' \
    '' \
    '[system_default_sect]' \
    'MinProtocol = TLSv1' \
    'CipherString = DEFAULT:@SECLEVEL=0' \
    > /etc/ssl/openssl_sql_legacy.cnf
ENV OPENSSL_CONF=/etc/ssl/openssl_sql_legacy.cnf

COPY --from=build /app/out .
EXPOSE 8080
ENV ASPNETCORE_URLS=http://+:8080
ENTRYPOINT ["dotnet", "MMSERP.Api.dll"]