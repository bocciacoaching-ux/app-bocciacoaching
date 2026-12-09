using BocciaCoaching.Infrastructure.Api;
using BocciaCoaching.Infrastructure.Auth;
using BocciaCoaching.Models.DTO.Admin;
using BocciaCoaching.Models.DTO.General;
using BocciaCoaching.Services.Admin;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace BocciaCoaching.Controllers.V1.Admin
{
    /// <summary>
    /// ES: Back office — gestión de usuarios y contraseñas. Solo rol Admin.
    /// </summary>
    [Route("api/v1/admin/users")]
    [Tags("Back office · Usuarios")]
    [Authorize(Roles = AuthRoles.Admin)]
    public sealed class AdminUsersController(IAdminUserService service) : ApiControllerBase
    {
        private const string GetByIdRoute = "AdminGetUserById";
        private Guid ActorId => User.GetUserId();

        /// <summary>Listado paginado con búsqueda (nombre, email, documento) y filtros por rol y estado.</summary>
        [HttpGet]
        public async Task<ActionResult<ResponseContract<PagedResult<AdminUserListItemDto>>>> Search([FromQuery] AdminUserQuery query, CancellationToken ct)
            => FromResult(await service.SearchAsync(query, ct));

        /// <summary>Detalle del usuario, con sesiones abiertas y número de equipos.</summary>
        [HttpGet("{userId:guid}", Name = GetByIdRoute)]
        public async Task<ActionResult<ResponseContract<AdminUserDetailDto>>> Get(Guid userId, CancellationToken ct)
            => FromResult(await service.GetAsync(userId, ct));

        /// <summary>
        /// Crea un usuario con contraseña temporal (se devuelve una sola vez). El usuario deberá cambiarla
        /// en su primer inicio de sesión.
        /// </summary>
        [HttpPost]
        [ProducesResponseType(StatusCodes.Status201Created)]
        [ProducesResponseType(StatusCodes.Status409Conflict)]
        public async Task<ActionResult<ResponseContract<AdminCreatedUserDto>>> Create(AdminCreateUserDto request, CancellationToken ct)
        {
            var result = await service.CreateAsync(ActorId, request, ct);
            return CreatedFromResult(result, GetByIdRoute, new { userId = result.Data?.User.UserId });
        }

        /// <summary>Actualiza los datos básicos del usuario.</summary>
        [HttpPut("{userId:guid}")]
        public async Task<ActionResult<ResponseContract<AdminUserDetailDto>>> Update(Guid userId, AdminUpdateUserDto request, CancellationToken ct)
            => FromResult(await service.UpdateAsync(ActorId, userId, request, ct));

        /// <summary>Activa o bloquea la cuenta. Al bloquear se cierran todas sus sesiones y se le notifica por correo.</summary>
        [HttpPut("{userId:guid}/status")]
        public async Task<ActionResult<ResponseContract<AdminUserDetailDto>>> SetStatus(Guid userId, AdminSetStatusDto request, CancellationToken ct)
            => FromResult(await service.SetStatusAsync(ActorId, userId, request, ct));

        /// <summary>Reemplaza los roles del usuario (Admin, Coach, Athlete, Support).</summary>
        [HttpPut("{userId:guid}/roles")]
        public async Task<ActionResult<ResponseContract<AdminUserDetailDto>>> SetRoles(Guid userId, AdminSetRolesDto request, CancellationToken ct)
            => FromResult(await service.SetRolesAsync(ActorId, userId, request, ct));

        /// <summary>Envía al usuario un código por correo para que él mismo restablezca su contraseña.</summary>
        [HttpPost("{userId:guid}/password-reset/send-code")]
        public async Task<ActionResult<ResponseContract<bool>>> SendResetCode(Guid userId, CancellationToken ct)
            => FromResult(await service.SendPasswordResetCodeAsync(ActorId, userId, ct));

        /// <summary>
        /// Genera una contraseña temporal (se devuelve una sola vez), obliga a cambiarla y cierra las sesiones.
        /// </summary>
        [HttpPost("{userId:guid}/password-reset/temporary")]
        public async Task<ActionResult<ResponseContract<AdminTemporaryPasswordDto>>> SetTemporaryPassword(Guid userId, CancellationToken ct)
            => FromResult(await service.SetTemporaryPasswordAsync(ActorId, userId, ct));

        /// <summary>Cierra todas las sesiones del usuario en todos sus dispositivos.</summary>
        [HttpPost("{userId:guid}/revoke-sessions")]
        public async Task<ActionResult<ResponseContract<bool>>> RevokeSessions(Guid userId, CancellationToken ct)
            => FromResult(await service.RevokeSessionsAsync(ActorId, userId, ct));
    }
}
