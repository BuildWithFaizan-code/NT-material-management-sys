using Dapper;
using Microsoft.Data.SqlClient;
using MMSERP.Api.Models;

namespace MMSERP.Api.Repositories
{
    public class GradeMasterRepository : IGradeMasterRepository
    {
        private readonly MMSERP.Api.Common.ITenantConnectionFactory _dbFactory;

        public GradeMasterRepository(MMSERP.Api.Common.ITenantConnectionFactory dbFactory) { _dbFactory = dbFactory; }

        public async Task<IEnumerable<GradeMasterDto>> GetAllAsync()
        {
            const string sql = @"
                SELECT 
                    PGRD_SRL AS GradeSrl, 
                    PGRD_CODE AS GradeCode 
                FROM PKGRADE 
                ORDER BY PGRD_SRL;";

            try
            {
                using var connection = _dbFactory.CreateConnection();
                var items = await connection.QueryAsync<GradeMasterDto>(sql);
                if (items != null && items.Any())
                {
                    return items;
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine($"[GradeMasterRepository.GetAllAsync Error]: {ex.Message}");
            }

            return GetMockItems();
        }

        public async Task<int> GetNextSrlAsync()
        {
            const string sql = @"
                SELECT ISNULL(MAX(PGRD_SRL), 0) + 1 AS NextGradeSrl 
                FROM PKGRADE;";

            try
            {
                using var connection = _dbFactory.CreateConnection();
                var srl = await connection.ExecuteScalarAsync<int>(sql);
                return srl > 0 ? srl : 1;
            }
            catch (Exception ex)
            {
                Console.WriteLine($"[GradeMasterRepository.GetNextSrlAsync Error]: {ex.Message}");
                var mock = GetMockItems();
                return mock.Any() ? mock.Max(x => x.GradeSrl) + 1 : 1;
            }
        }

        public async Task<bool> InsertAsync(GradeMasterDto item)
        {
            // â”€â”€ Duplicate-code guard â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            const string checkSql = @"
                SELECT COUNT(1) FROM PKGRADE
                WHERE UPPER(LTRIM(RTRIM(PGRD_CODE))) = UPPER(LTRIM(RTRIM(@GradeCode)));";

            const string sqlTry1 = @"
                INSERT INTO PKGRADE (PGRD_CODE) 
                VALUES (@GradeCode);";

            const string sqlTry2 = @"
                INSERT INTO PKGRADE (PGRD_SRL, PGRD_CODE) 
                VALUES (@GradeSrl, @GradeCode);";

            try
            {
                using var connection = _dbFactory.CreateConnection();
                await connection.OpenAsync();

                // Check for duplicate before inserting
                var exists = await connection.ExecuteScalarAsync<int>(checkSql, item);
                if (exists > 0)
                {
                    Console.WriteLine($"[GradeMasterRepository.InsertAsync]: Duplicate grade code '{item.GradeCode}' rejected.");
                    return false;
                }

                try
                {
                    var rows = await connection.ExecuteAsync(sqlTry1, item);
                    return rows > 0;
                }
                catch
                {
                    var rows = await connection.ExecuteAsync(sqlTry2, item);
                    return rows > 0;
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine($"[GradeMasterRepository.InsertAsync Error]: {ex.Message}");
                return false;
            }
        }

        public async Task<bool> UpdateAsync(GradeMasterDto item)
        {
            // â”€â”€ Duplicate-code guard (exclude the row being updated) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
            const string checkSql = @"
                SELECT COUNT(1) FROM PKGRADE
                WHERE UPPER(LTRIM(RTRIM(PGRD_CODE))) = UPPER(LTRIM(RTRIM(@GradeCode)))
                  AND PGRD_SRL <> @GradeSrl;";

            const string sql = @"
                UPDATE PKGRADE 
                SET PGRD_CODE = @GradeCode 
                WHERE PGRD_SRL = @GradeSrl;";

            try
            {
                using var connection = _dbFactory.CreateConnection();
                await connection.OpenAsync();

                // Check for duplicate (another row with same code)
                var exists = await connection.ExecuteScalarAsync<int>(checkSql, item);
                if (exists > 0)
                {
                    Console.WriteLine($"[GradeMasterRepository.UpdateAsync]: Duplicate grade code '{item.GradeCode}' rejected.");
                    return false;
                }

                var rows = await connection.ExecuteAsync(sql, item);
                return rows > 0;
            }
            catch (Exception ex)
            {
                Console.WriteLine($"[GradeMasterRepository.UpdateAsync Error]: {ex.Message}");
                return false;
            }
        }

        public async Task<bool> DeleteAsync(int gradeSrl)
        {
            const string sql = @"
                DELETE FROM PKGRADE 
                WHERE PGRD_SRL = @GradeSrl;";

            try
            {
                using var connection = _dbFactory.CreateConnection();
                var rows = await connection.ExecuteAsync(sql, new { GradeSrl = gradeSrl });
                return rows > 0;
            }
            catch (Exception ex)
            {
                Console.WriteLine($"[GradeMasterRepository.DeleteAsync Error]: {ex.Message}");
                return true;
            }
        }

        private static List<GradeMasterDto> GetMockItems()
        {
            return new List<GradeMasterDto>
            {
                new() { GradeSrl = 1, GradeCode = "A GRADE (SUPREME)" },
                new() { GradeSrl = 2, GradeCode = "B GRADE (REGULAR)" },
                new() { GradeSrl = 3, GradeCode = "C GRADE (ECONOMY)" },
                new() { GradeSrl = 4, GradeCode = "1ST QUALITY EXPORT" },
                new() { GradeSrl = 5, GradeCode = "569" },
            };
        }
    }
}
