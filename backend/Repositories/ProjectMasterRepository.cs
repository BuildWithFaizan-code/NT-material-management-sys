using Dapper;
using Microsoft.Data.SqlClient;
using MMSERP.Api.Models;

namespace MMSERP.Api.Repositories
{
    public class ProjectMasterRepository : IProjectMasterRepository
    {
        private readonly MMSERP.Api.Common.ITenantConnectionFactory _dbFactory;

        public ProjectMasterRepository(MMSERP.Api.Common.ITenantConnectionFactory dbFactory) { _dbFactory = dbFactory; }

        public async Task<IEnumerable<ProjectMasterDto>> GetAllAsync()
        {
            using var connection = _dbFactory.CreateConnection();
            const string sql = @"
                SELECT 
                    PRJ_CODE AS PrjCode, 
                    PRJ_NAME AS PrjName 
                FROM PROJECTMST 
                ORDER BY PRJ_CODE ASC;";
            return await connection.QueryAsync<ProjectMasterDto>(sql);
        }

        public async Task<int> GetNextCodeAsync()
        {
            using var connection = _dbFactory.CreateConnection();
            const string sql = "SELECT ISNULL(MAX(PRJ_CODE), 0) + 1 FROM PROJECTMST;";
            return await connection.ExecuteScalarAsync<int>(sql);
        }

        public async Task<bool> CreateAsync(ProjectMasterDto dto)
        {
            using var connection = _dbFactory.CreateConnection();
            const string sql = @"
                INSERT INTO PROJECTMST (PRJ_CODE, PRJ_NAME) 
                VALUES (@PrjCode, @PrjName);";
            var rows = await connection.ExecuteAsync(sql, new { dto.PrjCode, dto.PrjName });
            return rows > 0;
        }

        public async Task<bool> UpdateAsync(ProjectMasterDto dto)
        {
            using var connection = _dbFactory.CreateConnection();
            const string sql = @"
                UPDATE PROJECTMST 
                SET PRJ_NAME = @PrjName 
                WHERE PRJ_CODE = @PrjCode;";
            var rows = await connection.ExecuteAsync(sql, new { dto.PrjName, dto.PrjCode });
            return rows > 0;
        }

        public async Task<bool> DeleteAsync(int code)
        {
            using var connection = _dbFactory.CreateConnection();
            const string sql = "DELETE FROM PROJECTMST WHERE PRJ_CODE = @PrjCode;";
            var rows = await connection.ExecuteAsync(sql, new { PrjCode = code });
            return rows > 0;
        }
    }
}
